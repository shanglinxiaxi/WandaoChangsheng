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

public sealed record CoreTransactionIntent(
    string IntentId,
    string AggregateId,
    string IntentType,
    string Payload,
    IReadOnlyList<string> DependsOn);

public sealed record TransactionResult(
    bool Committed,
    string? RejectionReason,
    IReadOnlyList<WorldEvent> Events);

public interface IWorldState<TState>
{
    TState DeepClone();
    IReadOnlyList<string> ValidateInvariants();
}

public interface ICoreTransactionIntentHandler<TState>
{
    string IntentType { get; }
    void Validate(TState candidate, CoreTransactionIntent intent);
    IReadOnlyList<WorldEvent> Apply(TState candidate, CoreTransactionIntent intent, WorldDay day);
}

/// <summary>
/// Atomic coordinator contract. Handlers can only mutate a private candidate copy.
/// The live state is replaced once all handlers and invariants pass.
/// </summary>
public sealed class WorldTransactionCoordinator<TState>
    where TState : class, IWorldState<TState>
{
    private readonly IReadOnlyDictionary<string, ICoreTransactionIntentHandler<TState>> _handlers;
    private readonly HashSet<string> _receipts = new(StringComparer.Ordinal);
    private readonly List<WorldEvent> _eventLog = [];

    public WorldTransactionCoordinator(
        TState initialState,
        IEnumerable<ICoreTransactionIntentHandler<TState>> handlers)
    {
        State = initialState ?? throw new ArgumentNullException(nameof(initialState));
        _handlers = handlers.ToDictionary(x => x.IntentType, StringComparer.Ordinal);
    }

    public TState State { get; private set; }
    public IReadOnlyList<WorldEvent> EventLog => _eventLog.AsReadOnly();

    public TransactionResult Commit(
        IReadOnlyList<CoreTransactionIntent> intents,
        WorldDay day)
    {
        if (intents.Count == 0)
            return new(false, "事务没有变化意图。", []);

        var ids = intents.Select(x => x.IntentId).ToArray();
        if (ids.Any(string.IsNullOrWhiteSpace) || ids.Distinct(StringComparer.Ordinal).Count() != ids.Length)
            return new(false, "事务意图编号为空或重复。", []);
        if (ids.Any(_receipts.Contains))
            return new(false, "事务包含已处理的意图编号。", []);

        var candidate = State.DeepClone();
        var pendingEvents = new List<WorldEvent>();

        try
        {
            foreach (var intent in intents)
            {
                if (!_handlers.TryGetValue(intent.IntentType, out var handler))
                    return new(false, $"未知意图类型：{intent.IntentType}", []);
                handler.Validate(candidate, intent);
                pendingEvents.AddRange(handler.Apply(candidate, intent, day));
            }

            var violations = candidate.ValidateInvariants();
            if (violations.Count > 0)
                return new(false, string.Join("；", violations), []);

            // Commit point: replace state, append events and idempotency receipts together.
            State = candidate;
            _eventLog.AddRange(pendingEvents);
            foreach (var id in ids) _receipts.Add(id);
            return new(true, null, pendingEvents.AsReadOnly());
        }
        catch (Exception ex)
        {
            return new(false, ex.Message, []);
        }
    }
}
