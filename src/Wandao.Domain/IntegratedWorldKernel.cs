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
    /// Accepts a completed construction project after an engineering/governance inspection.
    /// Building creation, quality acceptance, final contract payment and event publication are atomic.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> CommissionConstruction(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string projectId,
        IReadOnlyList<string> inspectorPersonIds)
    {
        ArgumentNullException.ThrowIfNull(inspectorPersonIds);
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            var project = candidate.ProjectItems.FirstOrDefault(item => item.Id == projectId)
                ?? throw new InvalidOperationException("建设项目不存在：" + projectId);
            if (project.Progress < 100 || project.Defaulted || project.QualityAccepted)
                throw new InvalidOperationException("工程未完工、已违约或已验收，不能重复验收");
            if (inspectorPersonIds.Count == 0 ||
                inspectorPersonIds.Distinct(StringComparer.Ordinal).Count() != inspectorPersonIds.Count)
                throw new InvalidOperationException("验收人员为空或重复");
            var inspectors = inspectorPersonIds.Select(id =>
                candidate.Society.People.FirstOrDefault(person =>
                    person.Id == id && person.Active && person.RegionId == project.RegionId)
                ?? throw new InvalidOperationException("验收人员不存在、未在岗或不属于工程地区：" + id)).ToArray();
            if (inspectors.Sum(person => person.SkillRank(SocietySkill.Engineering)) < 3 ||
                inspectors.Sum(person => person.SkillRank(SocietySkill.Governance)) < 2)
                throw new InvalidOperationException("竣工验收需要工程技能合计至少3级、治理技能合计至少2级");
            if (candidate.BuildingItems.Any(building => building.Id == project.Id))
                throw new InvalidOperationException("同编号建筑已经存在");

            var accounts = candidate.EconomicAccountItems;
            var ledger = candidate.EconomicLedgerItems;
            if (project.Delegated && project.ContractTotal > project.ContractPaid)
            {
                var contractor = candidate.ContractorItems.FirstOrDefault(item => item.Id == project.ContractorId);
                var region = candidate.Society.Regions.First(item => item.Id == project.RegionId);
                if (contractor?.AccountId is not null && region.TreasuryAccountId is not null)
                {
                    var amount = project.ContractTotal - project.ContractPaid;
                    var transfer = EconomicLedgerEngine.Transfer(
                        accounts, ledger, $"construction:{project.Id}:milestone:{project.ContractTotal}",
                        day.Value, region.TreasuryAccountId, contractor.AccountId,
                        amount, "construction_final_payment", project.Id);
                    if (transfer.Success)
                    {
                        accounts = transfer.Accounts;
                        ledger = transfer.Entries;
                        project = project with { ContractPaid = project.ContractTotal };
                    }
                }
            }

            var building = new Building(
                project.Id, project.RegionId, project.Type, Condition: Math.Clamp(project.QualityScore, 0, 100));
            var eventId = $"construction:{project.Id}:commission:{day.Value}";
            var worldEvent = new WorldEvent(
                eventId, day, "construction_commissioned", project.Id,
                $"建设项目 {project.Id} 已通过竣工验收并转为正式建筑");
            var next = candidate with
            {
                Buildings = candidate.BuildingItems.Append(building).ToArray(),
                Projects = candidate.ProjectItems.Select(item =>
                    item.Id == project.Id ? project with { QualityAccepted = true } : item).ToArray(),
                EconomicAccounts = accounts,
                EconomicLedger = ledger,
                Events = candidate.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, worldEvent.Payload, project.Id)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>Registers a resting market order through the unified world transaction.</summary>
    public WorldKernelResult<IntegratedWorldState> PlaceMarketOrder(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        MarketOrder order)
    {
        ArgumentNullException.ThrowIfNull(order);
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            if (string.IsNullOrWhiteSpace(order.Id) ||
                candidate.MarketOrderItems.Any(existing => existing.Id == order.Id) ||
                order.CreatedDay != day.Value || order.Quantity <= 0 ||
                order.RemainingQuantity != order.Quantity || !order.Active ||
                !candidate.Society.Regions.Any(region => region.Id == order.RegionId) ||
                !candidate.EconomicAccountItems.Any(account => account.Id == order.AccountId && account.Active))
                throw new InvalidOperationException("市场订单参数无效、账户不可用或订单编号重复");

            var next = candidate with
            {
                MarketOrders = candidate.MarketOrderItems.Append(order).ToArray()
            };
            var eventId = "market-order:" + order.Id;
            var worldEvent = new WorldEvent(
                eventId, day, "market_order_placed", order.Id,
                $"账户 {order.AccountId} 挂单 {order.Side} {order.CommodityId} 数量 {order.Quantity}");
            next = next with
            {
                Events = next.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, worldEvent.Payload, order.Id)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>Registers a land lease whose rent is settled by the daily economy phase.</summary>
    public WorldKernelResult<IntegratedWorldState> RegisterLandLease(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        LandLeaseContract lease)
    {
        ArgumentNullException.ThrowIfNull(lease);
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            if (string.IsNullOrWhiteSpace(lease.Id) ||
                candidate.LandLeaseItems.Any(existing => existing.Id == lease.Id) ||
                !candidate.LandItems.Any(parcel => parcel.Id == lease.ParcelId) ||
                lease.RentPerPeriod < 0 || lease.PeriodDays < 1 ||
                lease.NextDueDay <= day.Value || lease.Arrears != 0 || !lease.Active)
                throw new InvalidOperationException("土地租赁合同参数无效或编号重复");

            var lessor = candidate.EconomicAccountItems.FirstOrDefault(account =>
                account.Id == lease.LessorAccountId && account.Active);
            var lessee = candidate.EconomicAccountItems.FirstOrDefault(account =>
                account.Id == lease.LesseeAccountId && account.Active);
            var parcel = candidate.LandItems.Single(x => x.Id == lease.ParcelId);
            if (lessor is null || lessee is null || lessor.Id == lessee.Id ||
                !StringComparer.Ordinal.Equals(lessor.OwnerId, parcel.OwnerId))
                throw new InvalidOperationException("出租方账户必须对应地块登记权利人，且承租账户必须有效");

            var next = candidate with
            {
                LandLeases = candidate.LandLeaseItems.Append(lease).ToArray()
            };
            var eventId = "land-lease:" + lease.Id;
            var worldEvent = new WorldEvent(
                eventId, day, "land_lease_registered", lease.Id,
                $"地块 {lease.ParcelId} 已登记租赁合同 {lease.Id}");
            next = next with
            {
                Events = next.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, worldEvent.Payload, lease.Id)).ToArray()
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
