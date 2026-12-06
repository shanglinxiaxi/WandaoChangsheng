namespace Wandao.Domain;

public readonly record struct WorldDay
{
    public WorldDay(int value)
    {
        if (value < 1) throw new ArgumentOutOfRangeException(nameof(value));
        Value = value;
    }

    public int Value { get; }
}

public sealed record WorldEvent(
    string EventId,
    WorldDay Day,
    string EventType,
    string AggregateId,
    string Payload);

public sealed record WorldIntent(
    string IntentId,
    string AggregateId,
    string IntentType,
    string Payload,
    IReadOnlyList<string> DependsOn);

public sealed record TransactionResult(
    bool Committed,
    string? RejectionReason,
    IReadOnlyList<WorldEvent> Events);

public sealed record WorldKernelResult<TState>(
    bool Committed,
    string? RejectionReason,
    TState State,
    long Revision,
    IReadOnlyList<WorldEvent> Events);

public sealed record WorldKernelSnapshot<TState>(TState State, long Revision);

public sealed record WorldTickContext(
    string TickId,
    WorldDay Day,
    long ExpectedRevision);

public interface IWorldState<TState>
{
    TState DeepClone();
    IReadOnlyList<string> ValidateInvariants();
}

public interface IWorldIntentHandler<TState>
{
    string IntentType { get; }
    void Validate(TState candidate, WorldIntent intent);
    IReadOnlyList<WorldEvent> Apply(TState candidate, WorldIntent intent, WorldDay day);
}

/// <summary>
/// A phase calculates a new candidate snapshot. It never commits or writes to the live kernel.
/// Dependencies are phase IDs; ordering is deterministic.
/// </summary>
public interface IWorldTickProposal<TState>
{
    TState Apply(TState candidate);
    IReadOnlyList<WorldEvent> Events => Array.Empty<WorldEvent>();
}

public sealed record WorldTickProposal<TState>(
    Func<TState, TState> ApplyChange,
    IReadOnlyList<WorldEvent>? PendingEvents = null) : IWorldTickProposal<TState>
{
    public TState Apply(TState candidate) => ApplyChange(candidate);
    public IReadOnlyList<WorldEvent> Events => PendingEvents ?? Array.Empty<WorldEvent>();
}

/// <summary>
/// Snapshot-only phase contract: proposal calculation receives an immutable baseline snapshot;
/// the resulting local proposal is later applied by the coordinator to the shared candidate.
/// </summary>
public interface IWorldSnapshotTickPhase<TState> : IWorldTickPhase<TState>
{
    IWorldTickProposal<TState> Propose(TState worldSnapshot, WorldTickContext context);
}

/// <summary>
/// A sequential phase runs after snapshot proposals have been applied. Use only when its
/// domain operation must observe the combined results of earlier phases (e.g. task execution).
/// It still calculates a private candidate and returns events; it never writes live state.
/// </summary>
public interface IWorldSequentialTickPhase<TState> : IWorldTickPhase<TState>
{
    (TState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
        TState candidate, WorldTickContext context);
}

public interface IWorldTickPhase<TState>
{
    string PhaseId { get; }
    int Order { get; }
    IReadOnlyList<string> DependsOn { get; }
    TState Execute(TState candidate, WorldTickContext context);
    IReadOnlyList<WorldEvent> Events(WorldTickContext context);
}

/// <summary>
/// The sole live-state writer. Transactions and WorldTick both pass through CommitCandidate,
/// so snapshot replacement, event append and idempotency receipts share one atomic boundary.
/// Callers may calculate in parallel, but commits are serialized by the kernel lock.
/// </summary>
public sealed class WorldTransactionCoordinator<TState>
    where TState : class, IWorldState<TState>
{
    private readonly object _gate = new();
    private readonly IReadOnlyDictionary<string, IWorldIntentHandler<TState>> _handlers;
    private HashSet<string> _receipts = new(StringComparer.Ordinal);
    private WorldEvent[] _eventLog = [];
    private TState _state;
    private long _revision;

    public WorldTransactionCoordinator(
        TState initialState,
        IEnumerable<IWorldIntentHandler<TState>> handlers,
        IEnumerable<WorldEvent>? initialEvents = null)
    {
        if (initialState is null) throw new ArgumentNullException(nameof(initialState));
        if (handlers is null) throw new ArgumentNullException(nameof(handlers));
        _state = initialState.DeepClone();
        _handlers = handlers.ToDictionary(x => x.IntentType, StringComparer.Ordinal);
        _eventLog = (initialEvents ?? []).ToArray();
        var initialEventIds = new HashSet<string>(StringComparer.Ordinal);
        if (_eventLog.Any(x => string.IsNullOrWhiteSpace(x.EventId) ||
            string.IsNullOrWhiteSpace(x.EventType) || !initialEventIds.Add(x.EventId)))
            throw new ArgumentException("初始世界事件编号为空或重复", nameof(initialEvents));
        var violations = _state.ValidateInvariants();
        if (violations.Count > 0)
            throw new ArgumentException("初始世界状态不满足约束：" + string.Join("；", violations), nameof(initialState));
    }

    public TState State { get { lock (_gate) return _state.DeepClone(); } }
    public long Revision { get { lock (_gate) return _revision; } }
    public WorldKernelSnapshot<TState> ReadSnapshot()
    {
        lock (_gate) return new WorldKernelSnapshot<TState>(_state.DeepClone(), _revision);
    }
    public IReadOnlyList<WorldEvent> EventLog
    {
        get { lock (_gate) return Array.AsReadOnly(_eventLog.ToArray()); }
    }

    /// <summary>Commits an already-calculated domain mutation through the sole write boundary.</summary>
    public WorldKernelResult<TState> CommitSnapshot(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        Func<TState, (TState State, IReadOnlyList<WorldEvent> Events)> calculate)
    {
        if (calculate is null) throw new ArgumentNullException(nameof(calculate));
        lock (_gate)
        {
            return CommitCandidate(transactionId, expectedRevision, [transactionId], day, calculate);
        }
    }

    /// <summary>
    /// Runs every registered phase against one private candidate. The live state is replaced once,
    /// only after the complete phase graph and final invariants pass.
    /// </summary>
    public WorldKernelResult<TState> RunWorldTick(
        WorldTickContext context,
        IReadOnlyList<IWorldTickPhase<TState>> phases)
    {
        if (context is null) throw new ArgumentNullException(nameof(context));
        if (phases is null) throw new ArgumentNullException(nameof(phases));
        lock (_gate)
        {
            if (context.Day.Value < 1)
                return Rejected("world_day_invalid");
            if (context.ExpectedRevision != _revision)
                return Rejected("world_revision_conflict");
            if (string.IsNullOrWhiteSpace(context.TickId))
                return Rejected("world_tick_id_required");
            if (_receipts.Contains(context.TickId))
                return Rejected("duplicate_world_tick");
            if (phases.Count == 0)
                return Rejected("world_tick_has_no_phases");

            IReadOnlyList<IWorldTickPhase<TState>> ordered;
            try { ordered = OrderPhases(phases); }
            catch (Exception ex) { return Rejected("world_tick_phase_graph_invalid:" + ex.Message); }

            return CommitCandidate(context.TickId, context.ExpectedRevision,
                [context.TickId], context.Day, candidate =>
                {
                    var pendingEvents = new List<WorldEvent>();
                    var current = candidate;
                    var snapshotOnly = candidate.DeepClone();
                    var proposals = new Dictionary<string, IWorldTickProposal<TState>>(StringComparer.Ordinal);
                    foreach (var phase in ordered.OfType<IWorldSnapshotTickPhase<TState>>())
                    {
                        var proposal = phase.Propose(snapshotOnly.DeepClone(), context)
                            ?? throw new InvalidOperationException("WorldTick 阶段返回了空提案：" + phase.PhaseId);
                        proposals.Add(phase.PhaseId, proposal);
                    }

                    foreach (var phase in ordered)
                    {
                        if (proposals.TryGetValue(phase.PhaseId, out var proposal))
                        {
                            current = proposal.Apply(current);
                            pendingEvents.AddRange(proposal.Events);
                        }
                        else if (phase is IWorldSequentialTickPhase<TState> sequential)
                        {
                            var execution = sequential.ExecuteWithEvents(current, context);
                            current = execution.State;
                            pendingEvents.AddRange(execution.Events ?? []);
                        }
                        else
                        {
                            current = phase.Execute(current, context);
                        }
                        if (current is null)
                            throw new InvalidOperationException("WorldTick 阶段返回了空状态：" + phase.PhaseId);
                        var violations = current.ValidateInvariants();
                        if (violations.Count > 0)
                            throw new InvalidOperationException(
                                "WorldTick 阶段 " + phase.PhaseId + " 违反世界约束：" + string.Join("；", violations));
                        pendingEvents.AddRange(phase.Events(context) ?? []);
                    }
                    return (current, (IReadOnlyList<WorldEvent>)pendingEvents);
                });
        }
    }

    /// <summary>Compatibility adapter for registered intent handlers; still uses the same commit point.</summary>
    public TransactionResult Commit(IReadOnlyList<WorldIntent> intents, WorldDay day)
    {
        if (intents is null) throw new ArgumentNullException(nameof(intents));
        lock (_gate)
        {
            if (intents.Count == 0)
                return new(false, "事务没有变化意图。", []);
            var ids = intents.Select(x => x.IntentId).ToArray();
            if (ids.Any(string.IsNullOrWhiteSpace) || ids.Distinct(StringComparer.Ordinal).Count() != ids.Length)
                return new(false, "事务意图编号为空或重复。", []);
            if (ids.Any(_receipts.Contains))
                return new(false, "事务包含已处理的意图编号。", []);

            var result = CommitCandidate("intent-batch:" + string.Join("|", ids), Revision, ids, day, candidate =>
            {
                var pendingEvents = new List<WorldEvent>();
                foreach (var intent in intents)
                {
                    if (!_handlers.TryGetValue(intent.IntentType, out var handler))
                        throw new InvalidOperationException("未知意图类型：" + intent.IntentType);
                    handler.Validate(candidate, intent);
                    pendingEvents.AddRange(handler.Apply(candidate, intent, day));
                }
                return (candidate, (IReadOnlyList<WorldEvent>)pendingEvents);
            });
            return new TransactionResult(result.Committed, result.RejectionReason, result.Events);
        }
    }

    private WorldKernelResult<TState> CommitCandidate(
        string transactionId,
        long expectedRevision,
        IReadOnlyList<string> receiptIds,
        WorldDay day,
        Func<TState, (TState State, IReadOnlyList<WorldEvent> Events)> calculate)
    {
        if (string.IsNullOrWhiteSpace(transactionId))
            return Rejected("transaction_id_required");
        if (expectedRevision != _revision)
            return Rejected("world_revision_conflict");
        if (receiptIds.Any(string.IsNullOrWhiteSpace) || receiptIds.Distinct(StringComparer.Ordinal).Count() != receiptIds.Count)
            return Rejected("invalid_or_duplicate_receipt");
        if (receiptIds.Any(_receipts.Contains) || _receipts.Contains(transactionId))
            return Rejected("duplicate_transaction");

        try
        {
            var candidate = _state.DeepClone();
            var calculated = calculate(candidate);
            var next = calculated.State ?? throw new InvalidOperationException("事务返回了空世界状态");
            var violations = next.ValidateInvariants();
            if (violations.Count > 0)
                return Rejected("world_invariant_violation:" + string.Join("；", violations));

            var pendingEvents = calculated.Events ?? [];
            var knownEventIds = _eventLog.Select(x => x.EventId).ToHashSet(StringComparer.Ordinal);
            foreach (var item in pendingEvents)
            {
                if (string.IsNullOrWhiteSpace(item.EventId) || string.IsNullOrWhiteSpace(item.EventType) ||
                    item.Day != day || !knownEventIds.Add(item.EventId))
                    return Rejected("invalid_or_duplicate_world_event");
            }

            var nextRevision = checked(_revision + 1);
            var committedState = next.DeepClone();
            var resultState = committedState.DeepClone();
            var resultEvents = Array.AsReadOnly(pendingEvents.ToArray());
            var nextEventLog = _eventLog.Concat(pendingEvents).ToArray();
            var nextReceipts = new HashSet<string>(_receipts, StringComparer.Ordinal);
            foreach (var id in receiptIds) nextReceipts.Add(id);
            nextReceipts.Add(transactionId);

            // Prepare every allocation before swapping the committed references under the lock.
            _state = committedState;
            _eventLog = nextEventLog;
            _receipts = nextReceipts;
            _revision = nextRevision;
            return new WorldKernelResult<TState>(true, null, resultState, _revision, resultEvents);
        }
        catch (OverflowException)
        {
            return Rejected("world_revision_overflow");
        }
        catch (Exception ex)
        {
            return Rejected("transaction_rejected:" + ex.Message);
        }
    }

    private WorldKernelResult<TState> Rejected(string reason) =>
        new(false, reason, _state.DeepClone(), _revision, []);

    private static IReadOnlyList<IWorldTickPhase<TState>> OrderPhases(
        IReadOnlyList<IWorldTickPhase<TState>> phases)
    {
        var byId = new Dictionary<string, IWorldTickPhase<TState>>(StringComparer.Ordinal);
        foreach (var phase in phases)
            if (phase is null || string.IsNullOrWhiteSpace(phase.PhaseId) ||
                !byId.TryAdd(phase.PhaseId, phase))
                throw new InvalidOperationException("阶段 ID 为空或重复");

        var indegree = byId.Keys.ToDictionary(x => x, _ => 0, StringComparer.Ordinal);
        var dependents = byId.Keys.ToDictionary(x => x, _ => new List<string>(), StringComparer.Ordinal);
        foreach (var phase in phases)
        {
            var dependencies = phase.DependsOn ?? [];
            if (dependencies.Distinct(StringComparer.Ordinal).Count() != dependencies.Count)
                throw new InvalidOperationException("阶段依赖重复：" + phase.PhaseId);
            foreach (var dependency in dependencies)
            {
                if (!byId.ContainsKey(dependency))
                    throw new InvalidOperationException("阶段依赖未注册：" + phase.PhaseId + " -> " + dependency);
                indegree[phase.PhaseId]++;
                dependents[dependency].Add(phase.PhaseId);
            }
        }

        var ready = new SortedSet<(int Order, string Id)>(
            Comparer<(int Order, string Id)>.Create((a, b) =>
            {
                var order = a.Order.CompareTo(b.Order);
                return order != 0 ? order : StringComparer.Ordinal.Compare(a.Id, b.Id);
            }));
        foreach (var phase in phases.Where(x => indegree[x.PhaseId] == 0))
            ready.Add((phase.Order, phase.PhaseId));

        var ordered = new List<IWorldTickPhase<TState>>(phases.Count);
        while (ready.Count > 0)
        {
            var item = ready.Min;
            ready.Remove(item);
            ordered.Add(byId[item.Id]);
            foreach (var dependent in dependents[item.Id])
                if (--indegree[dependent] == 0)
                    ready.Add((byId[dependent].Order, dependent));
        }
        if (ordered.Count != phases.Count)
            throw new InvalidOperationException("阶段依赖存在循环");
        return ordered.AsReadOnly();
    }
}
