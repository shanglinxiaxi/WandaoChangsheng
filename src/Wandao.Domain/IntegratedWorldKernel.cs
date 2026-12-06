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
        "construction", "governance", "cultivation", "society", "tasks", "travel"
    });
    private readonly WorldTransactionCoordinator<IntegratedWorldState> _coordinator;
    private readonly WorldTransactionEngine _commands;

    public IntegratedWorldKernel(
        IntegratedWorldState initialState,
        IEnumerable<IWorldTickPhase<IntegratedWorldState>>? initialTickPhases = null)
    {
        if (initialState is null) throw new ArgumentNullException(nameof(initialState));
        _coordinator = new WorldTransactionCoordinator<IntegratedWorldState>(
            initialState,
            Array.Empty<IWorldIntentHandler<IntegratedWorldState>>(),
            initialState.EventItems.Select(item => new WorldEvent(
                item.Id, new WorldDay(item.Day), item.Type, item.SubjectId ?? "world", item.Summary)));
        _commands = new WorldTransactionEngine();
        TickPhases = Array.AsReadOnly((initialTickPhases ?? IntegratedWorldTickPipeline.CreateDefault()).ToArray());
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
    public WorldKernelResult<IntegratedWorldState> StartTravel(
        string transactionId, long expectedRevision, WorldDay day, string travelId,
        IReadOnlyList<string> actorIds, string originRegionId, string destinationRegionId) =>
        CommitTravelMutation(transactionId, expectedRevision, day,
            state => WorldTravelEngine.Start(state, travelId, actorIds, originRegionId, destinationRegionId, day),
            travelId, "world_travel_departed", "旅行已经出发：" + originRegionId + " → " + destinationRegionId);

    public WorldKernelResult<IntegratedWorldState> InterruptTravel(
        string transactionId, long expectedRevision, WorldDay day, string travelId, string reason) =>
        CommitTravelMutation(transactionId, expectedRevision, day,
            state => WorldTravelEngine.Interrupt(state, travelId, reason),
            travelId, "world_travel_interrupted", "旅行已中断：" + reason);

    public WorldKernelResult<IntegratedWorldState> ResumeTravel(
        string transactionId, long expectedRevision, WorldDay day, string travelId) =>
        CommitTravelMutation(transactionId, expectedRevision, day,
            state => WorldTravelEngine.Resume(state, travelId),
            travelId, "world_travel_resumed", "旅行已从中断位置恢复");

    public WorldKernelResult<IntegratedWorldState> CancelTravel(
        string transactionId, long expectedRevision, WorldDay day, string travelId) =>
        CommitTravelMutation(transactionId, expectedRevision, day,
            state => WorldTravelEngine.Cancel(state, travelId),
            travelId, "world_travel_cancelled", "旅行已取消，人员保留在当前抵达地区");

    private WorldKernelResult<IntegratedWorldState> CommitTravelMutation(
        string transactionId, long expectedRevision, WorldDay day,
        Func<IntegratedWorldState, IntegratedWorldState> mutate,
        string travelId, string eventType, string summary)
    {
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            var next = mutate(candidate);
            var eventId = transactionId + ":travel:" + travelId + ":" + eventType;
            var worldEvent = new WorldEvent(eventId, day, eventType, travelId, summary);
            next = next with
            {
                Events = next.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, eventType, summary, travelId)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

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
    /// Changes background cultivation through the same atomic world transaction boundary.
    /// The scene layer never writes cultivation profiles directly.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> SetAutoCultivation(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string personId,
        bool enabled)
    {
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            if (day.Value != candidate.Society.Day)
                throw new InvalidOperationException("自动修炼设置只能在当前世界日提交");
            if (candidate.Society.People.All(person =>
                person.Id != personId || !person.Active))
                throw new InvalidOperationException("只有当前存活人物可以设置自动修炼");
            var profile = candidate.CultivationProfileItems.FirstOrDefault(item =>
                item.PersonId == personId)
                ?? throw new InvalidOperationException("修行档案不存在：" + personId);
            if (profile.AutoCultivation == enabled)
                throw new InvalidOperationException("自动修炼已经处于目标状态");

            var updatedProfile = profile with { AutoCultivation = enabled };
            var eventId = "cultivation:auto:" + transactionId;
            var description = enabled
                ? $"人物 {personId} 已开启自动修炼，日常仍受精力和每日修为上限约束"
                : $"人物 {personId} 已暂停自动修炼";
            var worldEvent = new WorldEvent(
                eventId, day, enabled ? "auto_cultivation_enabled" : "auto_cultivation_disabled",
                personId, description);
            var next = candidate with
            {
                CultivationProfiles = candidate.CultivationProfileItems.Select(item =>
                    item.PersonId == personId ? updatedProfile : item).ToArray(),
                Events = candidate.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, description, personId)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>
    /// Performs a deterministic, explicitly requested cultivation breakthrough.
    /// The profile, consumed energy/spirit stones and event commit atomically.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> AttemptBreakthrough(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string personId,
        int roll,
        int energyCost = 40,
        int spiritStoneCost = 3)
    {
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            var profile = candidate.CultivationProfileItems.FirstOrDefault(item => item.PersonId == personId)
                ?? throw new InvalidOperationException("修行档案不存在：" + personId);
            if (day.Value < profile.LastPracticeDay)
                throw new InvalidOperationException("纪年不能倒退，突破尚未结算");
            if (roll is < 0 or >= 100)
                throw new ArgumentOutOfRangeException(nameof(roll));
            if (energyCost < 0 || spiritStoneCost < 0)
                throw new ArgumentOutOfRangeException(nameof(energyCost));

            var required = 100 + (int)profile.Realm * 150 + profile.RealmStage * 100;
            if (profile.RealmProgress < required)
                throw new InvalidOperationException("修为积累不足，尚未达到突破条件");
            if (profile.Energy < energyCost)
                throw new InvalidOperationException("精力不足，无法承受突破");
            if (profile.SpiritStones < spiritStoneCost)
                throw new InvalidOperationException("灵石不足，无法稳定突破");

            var techniqueBonus = (profile.Technique?.EffectiveBonusPercent ?? 0) / 2;
            var chance = Math.Clamp(
                40 + profile.Comprehension * 2 / 5 + profile.Constitution / 5 +
                techniqueBonus - (int)profile.Realm * 4 - profile.RealmStage * 3,
                5, 95);
            var success = roll < chance;
            var nextRealm = profile.Realm;
            var nextStage = profile.RealmStage;
            if (success)
            {
                if (profile.RealmStage < 3)
                    nextStage++;
                else if ((int)profile.Realm < EnumCompatibility.GetValues<CultivationRealm>().Length - 1)
                {
                    nextRealm = (CultivationRealm)((int)profile.Realm + 1);
                    nextStage = 0;
                }
            }

            var nextProfile = profile with
            {
                Realm = nextRealm,
                RealmStage = nextStage,
                RealmProgress = success ? 0 :
                    Math.Clamp(profile.RealmProgress - required / 10, 0, profile.RealmProgress),
                Energy = profile.Energy - energyCost,
                SpiritStones = profile.SpiritStones - spiritStoneCost,
                DailyExperience = 0,
                LastPracticeDay = day.Value
            };
            var eventId = $"cultivation:breakthrough:{personId}:{day.Value}";
            var outcome = success
                ? $"人物 {personId} 突破成功，境界提升为 {nextRealm}，阶段 {nextStage}"
                : $"人物 {personId} 突破失败，损失部分修为进度";
            var worldEvent = new WorldEvent(
                eventId, day, success ? "cultivation_breakthrough_succeeded" : "cultivation_breakthrough_failed",
                personId, outcome);
            var next = candidate with
            {
                CultivationProfiles = candidate.CultivationProfileItems.Select(item =>
                    item.PersonId == personId ? nextProfile : item).ToArray(),
                Events = candidate.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, worldEvent.Payload, personId)).ToArray()
            };
            return (next, (IReadOnlyList<WorldEvent>)[worldEvent]);
        });
    }

    /// <summary>
    /// Starts a construction project after validating land, prerequisites, labor, skills,
    /// materials and fiscal funding. Land reservation and all payments are atomic.
    /// </summary>
    public WorldKernelResult<IntegratedWorldState> StartConstruction(
        string transactionId,
        long expectedRevision,
        WorldDay day,
        string projectId,
        string requesterId,
        string regionId,
        BuildingType type,
        string parcelId,
        IReadOnlyList<string> workerIds,
        bool delegated = false,
        string? contractorId = null,
        bool authorized = false,
        int contractDueDay = 0)
    {
        if (workerIds is null) throw new ArgumentNullException(nameof(workerIds));
        return _coordinator.CommitSnapshot(transactionId, expectedRevision, day, candidate =>
        {
            if (string.IsNullOrWhiteSpace(projectId) || string.IsNullOrWhiteSpace(requesterId) ||
                candidate.ProjectItems.Any(project => project.Id == projectId) ||
                candidate.BuildingItems.Any(building => building.Id == projectId))
                throw new InvalidOperationException("建设项目编号为空、重复或已经竣工");
            var region = candidate.Society.Regions.FirstOrDefault(item => item.Id == regionId)
                ?? throw new InvalidOperationException("建设地区不存在：" + regionId);
            var parcel = candidate.LandItems.FirstOrDefault(item => item.Id == parcelId)
                ?? throw new InvalidOperationException("建设地块不存在：" + parcelId);
            var blueprint = ConstructionBlueprints.Get(type);
            if (parcel.RegionId != regionId || parcel.Area < blueprint.MinimumLandArea ||
                parcel.ReservedByProjectId is not null || parcel.Use == LandUse.ConstructionSite)
                throw new InvalidOperationException("建设地块地区、面积或占用状态不符合蓝图要求");
            if (parcel.Title == LandTitle.Private
                ? parcel.OwnerId != requesterId
                : !authorized)
                throw new InvalidOperationException("建设缺少地块权利人许可或公共土地审批");
            if (contractDueDay != 0 && contractDueDay <= day.Value)
                throw new InvalidOperationException("工程合同截止日期必须晚于开工日期");

            var population = candidate.Society.Households
                .Where(home => home.RegionId == regionId).Sum(home => home.Population);
            if (population < blueprint.MinimumPopulation || region.Order < blueprint.MinimumOrder)
                throw new InvalidOperationException("地区人口或秩序未达到该建筑的营造门槛");
            var existingTypes = candidate.BuildingItems
                .Where(building => building.RegionId == regionId)
                .Select(building => building.Type).ToHashSet();
            if (blueprint.Prerequisites.Any(required => !existingTypes.Contains(required)))
                throw new InvalidOperationException("缺少前置建筑：" +
                    string.Join(",", blueprint.Prerequisites.Where(required => !existingTypes.Contains(required))));

            var treasuryId = region.TreasuryAccountId
                ?? throw new InvalidOperationException("建设地区尚未配置统一财政账户");
            var expenseId = region.FiscalExpenseAccountId
                ?? throw new InvalidOperationException("建设地区尚未配置财政支出账户");
            var accounts = candidate.EconomicAccountItems;
            var ledger = candidate.EconomicLedgerItems;
            IReadOnlyList<string> committedWorkerIds;
            IReadOnlyDictionary<SocietySkill, int> contractorSkillSnapshot = new Dictionary<SocietySkill, int>();
            string? assignedContractorId = null;
            var contractTotal = 0;
            var contractPaid = 0;
            var materials = candidate.StockItems.ToArray();

            if (delegated)
            {
                if (!authorized || workerIds.Count != 0 || string.IsNullOrWhiteSpace(contractorId))
                    throw new InvalidOperationException("委托建设必须具有正式授权、承包方且不得同时指定自营工人");
                var contractor = candidate.ContractorItems.FirstOrDefault(item =>
                    item.Id == contractorId && item.RegionId == regionId && item.Active)
                    ?? throw new InvalidOperationException("承包方不存在、停用或不属于建设地区");
                if (contractor.AvailableLabor < blueprint.MinimumLabor || contractor.AccountId is null)
                    throw new InvalidOperationException("承包方劳动力不足或未配置结算账户");
                foreach (var requirement in blueprint.MinimumSkills)
                    if (contractor.Skills.GetValueOrDefault(requirement.Key.ToString()) < requirement.Value)
                        throw new InvalidOperationException("承包方技能不足：" + requirement.Key);
                contractTotal = checked(blueprint.TreasuryCost * 2);
                contractPaid = checked((contractTotal * 30 + 99) / 100);
                var deposit = EconomicLedgerEngine.Transfer(
                    accounts, ledger, $"construction:{projectId}:deposit", day.Value,
                    treasuryId, contractor.AccountId, contractPaid,
                    "construction_deposit", projectId);
                if (!deposit.Success)
                    throw new InvalidOperationException(deposit.RejectionReason);
                accounts = deposit.Accounts;
                ledger = deposit.Entries;
                assignedContractorId = contractor.Id;
                contractorSkillSnapshot = EnumCompatibility.GetValues<SocietySkill>()
                    .Where(skill => contractor.Skills.ContainsKey(skill.ToString()))
                    .ToDictionary(skill => skill, skill => contractor.Skills[skill.ToString()]);
                committedWorkerIds = [];
            }
            else
            {
                if (workerIds.Count != workerIds.Distinct(StringComparer.Ordinal).Count() ||
                    workerIds.Count < blueprint.MinimumLabor)
                    throw new InvalidOperationException("自营建设人员数量不足或编号重复");
                var projectWorkers = candidate.ProjectItems
                    .Where(project => !project.Defaulted && project.Progress < 100)
                    .SelectMany(project => project.WorkerIds ?? []);
                var taskWorkers = candidate.TaskAssignmentItems
                    .Where(assignment => assignment.Status is TaskAssignmentStatus.Assigned or
                        TaskAssignmentStatus.InProgress or TaskAssignmentStatus.Deferred)
                    .SelectMany(assignment => assignment.ActorIds);
                if (projectWorkers.Concat(taskWorkers).Intersect(workerIds, StringComparer.Ordinal).Any())
                    throw new InvalidOperationException("施工人员已经被其他未完工项目或待执行任务占用");
                var workers = workerIds.Select(id => candidate.Society.People.FirstOrDefault(person =>
                    person.Id == id && person.Active && person.RegionId == regionId && person.Energy > 0)
                    ?? throw new InvalidOperationException("施工人员不存在、未在岗或不属于建设地区：" + id)).ToArray();
                foreach (var requirement in blueprint.MinimumSkills)
                    if (workers.Sum(worker => worker.SkillRank(requirement.Key)) < requirement.Value)
                        throw new InvalidOperationException("自营施工技能不足：" + requirement.Key);

                var stockIndex = Array.FindIndex(materials, stock => stock.RegionId == regionId);
                if (stockIndex < 0)
                    throw new InvalidOperationException("建设地区没有材料库存账");
                var stock = materials[stockIndex];
                var remaining = stock.Items.ToDictionary(pair => pair.Key, pair => pair.Value, StringComparer.Ordinal);
                foreach (var requirement in blueprint.MaterialCost)
                {
                    if (remaining.GetValueOrDefault(requirement.Key) < requirement.Value)
                        throw new InvalidOperationException("建筑材料不足：" + requirement.Key);
                    remaining[requirement.Key] -= requirement.Value;
                }
                materials[stockIndex] = stock with { Items = remaining };
                var payment = EconomicLedgerEngine.Transfer(
                    accounts, ledger, $"construction:{projectId}:self-build", day.Value,
                    treasuryId, expenseId, blueprint.TreasuryCost,
                    "construction_self_build", projectId);
                if (!payment.Success)
                    throw new InvalidOperationException(payment.RejectionReason);
                accounts = payment.Accounts;
                ledger = payment.Entries;
                committedWorkerIds = workerIds.ToArray();
            }

            var project = new ConstructionProject(
                projectId, regionId, type,
                Delegated: delegated,
                ContractorSkills: contractorSkillSnapshot,
                MaterialsCommitted: !delegated,
                LandParcelId: parcelId,
                ContractorId: assignedContractorId,
                WorkerIds: committedWorkerIds,
                ContractTotal: contractTotal,
                ContractPaid: contractPaid,
                ContractStartDay: day.Value,
                ContractDueDay: contractDueDay);
            var reservedParcel = parcel with
            {
                Use = LandUse.ConstructionSite,
                ReservedByProjectId = projectId
            };
            var eventId = $"construction:{projectId}:started";
            var worldEvent = new WorldEvent(
                eventId, day, "construction_started", projectId,
                $"建设项目 {projectId} 已开工，地块、材料与资金已锁定");
            var next = candidate with
            {
                Land = candidate.LandItems.Select(item =>
                    item.Id == parcelId ? reservedParcel : item).ToArray(),
                Projects = candidate.ProjectItems.Append(project).ToArray(),
                Stocks = materials,
                EconomicAccounts = accounts,
                EconomicLedger = ledger,
                Events = candidate.EventItems.Append(new WorldEventRecord(
                    eventId, day.Value, worldEvent.EventType, worldEvent.Payload, projectId)).ToArray()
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
        if (inspectorPersonIds is null) throw new ArgumentNullException(nameof(inspectorPersonIds));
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
                Land = candidate.LandItems.Select(parcel =>
                    parcel.ReservedByProjectId == project.Id
                        ? parcel with { ReservedByProjectId = null }
                        : parcel).ToArray(),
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
        if (order is null) throw new ArgumentNullException(nameof(order));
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
        if (lease is null) throw new ArgumentNullException(nameof(lease));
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
        if (intents is null) throw new ArgumentNullException(nameof(intents));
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
        var invalidPhaseContracts = TickPhases
            .Where(phase => phase.PhaseId is "society" or "tasks" or "travel"
                ? phase is not IWorldSequentialTickPhase<IntegratedWorldState>
                : phase is not IWorldSnapshotTickPhase<IntegratedWorldState>)
            .Select(phase => phase.PhaseId)
            .OrderBy(id => id, StringComparer.Ordinal)
            .ToArray();
        if (invalidPhaseContracts.Length > 0)
            return new(false, "world_tick_phase_contract_invalid:" +
                string.Join(",", invalidPhaseContracts), snapshot.State, snapshot.Revision, []);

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
