namespace Wandao.Domain;

/// <summary>
/// Public application-facing entry for integrated world writes. Command batches and daily ticks
/// are committed by the same WorldTransactionCoordinator instance.
/// </summary>
public sealed class IntegratedWorldKernel
{
    private const string DayAdvancePhaseId = "world.day.advance";
    public static IReadOnlyList<string> RequiredTickPhaseIds { get; } = Array.AsReadOnly(new[]
    {
        "environment", "population", "agriculture", "economy",
        "construction", "governance", "cultivation", "tasks"
    });
    private readonly WorldTransactionCoordinator<IntegratedWorldState> _coordinator;
    private readonly WorldTransactionEngine _commands;

    public IntegratedWorldKernel(
        IntegratedWorldState initialState,
        IEnumerable<IWorldTickPhase<IntegratedWorldState>>? initialTickPhases = null)
    {
        ArgumentNullException.ThrowIfNull(initialState);
        _coordinator = new WorldTransactionCoordinator<IntegratedWorldState>(
            initialState,
            Array.Empty<IWorldIntentHandler<IntegratedWorldState>>(),
            initialState.EventItems.Select(item => new WorldEvent(
                item.Id, new WorldDay(item.Day), item.Type, item.SubjectId ?? "world", item.Summary)));
        _commands = new WorldTransactionEngine();
        TickPhases = Array.AsReadOnly((initialTickPhases ?? []).ToArray());
        if (TickPhases.Any(x => x is null || x.PhaseId == DayAdvancePhaseId) ||
            TickPhases.Select(x => x.PhaseId).Distinct(StringComparer.Ordinal).Count() != TickPhases.Count)
            throw new ArgumentException("WorldTick 阶段为空、ID 重复或占用了内核保留 ID", nameof(initialTickPhases));
    }

    public IntegratedWorldState State => _coordinator.State;
    public long Revision => _coordinator.Revision;
    public IReadOnlyList<WorldEvent> EventLog => _coordinator.EventLog;
    public WorldKernelSnapshot<IntegratedWorldState> ReadSnapshot() => _coordinator.ReadSnapshot();
    public IReadOnlyList<IWorldTickPhase<IntegratedWorldState>> TickPhases { get; }

    /// <summary>
    /// Applies a double-entry cash transfer through the same atomic world commit boundary.
    /// The ledger entry and its world event are published together with account balances.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> TransferFunds(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string debitAccountId,
        string creditAccountId,
        long amount,
        string entryType,
        string referenceId)
    {
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            var entryId = "ledger:" + transactionId;
            var transfer = EconomicLedgerEngine.Transfer(
                candidate.EconomicAccountItems,
                candidate.EconomicLedgerItems,
                entryId,
                day.Value,
                debitAccountId,
                creditAccountId,
                amount,
                entryType,
                referenceId);
            if (!transfer.Success)
                throw new InvalidOperationException(transfer.RejectionReason);

            var worldEvent = new WorldEvent(
                entryId, day, "economic_transfer_posted", debitAccountId,
                $"账户 {debitAccountId} 向 {creditAccountId} 转账 {amount}");
            var eventRecord = new WorldEventRecord(
                entryId, day.Value, worldEvent.EventType, worldEvent.Payload, debitAccountId);
            var next = candidate with
            {
                EconomicAccounts = transfer.Accounts,
                EconomicLedger = transfer.Entries,
                Events = candidate.EventItems.Append(eventRecord).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>
    /// Issues a loan by transferring lender cash to the borrower and recording the debt contract
    /// in the same atomic world transaction.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> IssueLoan(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string debtId,
        string borrowerAccountId,
        string lenderAccountId,
        long principal,
        int annualInterestBasisPoints,
        int dueDay)
    {
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            if (string.IsNullOrWhiteSpace(debtId) ||
                candidate.EconomicDebtItems.Any(debt => debt.Id == debtId) ||
                principal <= 0 || annualInterestBasisPoints < 0 || dueDay <= day.Value)
                throw new InvalidOperationException("贷款合同参数无效或债务编号重复");

            var entryId = "loan:" + debtId + ":disbursement";
            var transfer = EconomicLedgerEngine.Transfer(
                candidate.EconomicAccountItems,
                candidate.EconomicLedgerItems,
                entryId,
                day.Value,
                lenderAccountId,
                borrowerAccountId,
                principal,
                "loan_disbursement",
                debtId);
            if (!transfer.Success)
                throw new InvalidOperationException(transfer.RejectionReason);

            var debt = new EconomicDebtContract(
                debtId, borrowerAccountId, lenderAccountId, principal,
                annualInterestBasisPoints, day.Value, dueDay);
            var worldEvent = new WorldEvent(
                entryId, day, "loan_issued", debtId,
                $"贷款 {debtId} 已发放本金 {principal}");
            var next = candidate with
            {
                EconomicAccounts = transfer.Accounts,
                EconomicLedger = transfer.Entries,
                EconomicDebts = candidate.EconomicDebtItems.Append(debt).ToArray(),
                Events = candidate.EventItems.Append(new WorldEventRecord(
                    entryId, day.Value, worldEvent.EventType, worldEvent.Payload, debtId)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>
    /// Calculates a domain command batch on a private candidate and commits it through the kernel.
    /// This is the only supported way for application code to commit IntegratedWorldState changes.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> CommitIntents(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        IReadOnlyList<DomainWorldIntent> intents)
    {
        ArgumentNullException.ThrowIfNull(intents);
        var snapshot = ReadSnapshot();
        if (intents.Count == 0)
            return new(false, "transaction_has_no_intents", snapshot.State, snapshot.Revision, []);
        if (intents.Any(x => string.IsNullOrWhiteSpace(x.Id)) ||
            intents.Select(x => x.Id).Distinct(StringComparer.Ordinal).Count() != intents.Count)
            return new(false, "invalid_or_duplicate_intent_id", snapshot.State, snapshot.Revision, []);

        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            var previousEventCount = candidate.EventItems.Count;
            var result = _commands.Execute(candidate, transactionId, intents, advanceDay: false);
            var committedEvents = result.State.EventItems.Skip(previousEventCount)
                .Select(item => new WorldEvent(
                    item.Id, new WorldDay(item.Day), item.Type,
                    item.SubjectId ?? "world", item.Summary)).ToArray();
            return (result.State, (IReadOnlyList<WorldEvent>)committedEvents);
        });
    }

    /// <summary>
    /// Executes all configured daily phases and advances the calendar in one atomic commit.
    /// No partial phase result is published if any phase fails.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> RunWorldTick(
        string tickId,
        long expectedRevision,
        WorldDay targetDay)
    {
        var snapshot = ReadSnapshot();
        if (targetDay.Value != snapshot.State.Society.Day + 1)
            return new(false, "world_day_not_next:" + snapshot.State.Society.Day, snapshot.State, snapshot.Revision, []);
        var registeredIds = TickPhases.Select(x => x.PhaseId).ToHashSet(StringComparer.Ordinal);
        var missing = RequiredTickPhaseIds.Except(registeredIds, StringComparer.Ordinal).ToArray();
        var unsupported = registeredIds.Except(RequiredTickPhaseIds, StringComparer.Ordinal).ToArray();
        if (missing.Length > 0 || unsupported.Length > 0)
            return new(false,
                "world_tick_phase_registration_invalid:missing=" + string.Join(",", missing) +
                ";unsupported=" + string.Join(",", unsupported), snapshot.State, snapshot.Revision, []);
        for (var index = 0; index < RequiredTickPhaseIds.Count; index++)
        {
            var phase = TickPhases.Single(x => x.PhaseId == RequiredTickPhaseIds[index]);
            if (phase.Order != index ||
                (index > 0 && !(phase.DependsOn ?? []).Contains(RequiredTickPhaseIds[index - 1], StringComparer.Ordinal)))
                return new(false, "world_tick_stage_order_invalid:" + phase.PhaseId, snapshot.State, snapshot.Revision, []);
        }

        var context = new WorldTickContext(tickId, targetDay, expectedRevision);
        var phases = TickPhases.ToList();
        phases.Add(new AdvanceIntegratedWorldDayPhase(TickPhases.Select(x => x.PhaseId).ToArray()));
        return _coordinator.RunWorldTick(context, phases);
    }

    private sealed class AdvanceIntegratedWorldDayPhase(
        IReadOnlyList<string> dependencies) : IWorldTickPhase<IntegratedWorldState>
    {
        public string PhaseId => DayAdvancePhaseId;
        public int Order => int.MaxValue;
        public IReadOnlyList<string> DependsOn => dependencies;

        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context)
        {
            if (context.Day.Value != candidate.Society.Day + 1)
                throw new InvalidOperationException("世界日期必须连续推进");
            var nextVersion = checked(candidate.Society.Version + 1);
            var eventId = $"world-day-advanced:{context.Day.Value}";
            if (candidate.EventItems.Any(x => x.Id == eventId))
                throw new InvalidOperationException("世界日结算事件已存在");
            var dayEvent = new WorldEventRecord(
                eventId, context.Day.Value, "world_day_advanced",
                $"世界进入第 {context.Day.Value} 日");
            return candidate with
            {
                Society = candidate.Society with
                {
                    Day = context.Day.Value,
                    Version = nextVersion
                },
                Events = candidate.EventItems.Append(dayEvent).ToArray()
            };
        }

        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent(
                $"world-day-advanced:{context.Day.Value}",
                context.Day,
                "world_day_advanced",
                "world",
                $"世界进入第 {context.Day.Value} 日")
        ];
    }
}
