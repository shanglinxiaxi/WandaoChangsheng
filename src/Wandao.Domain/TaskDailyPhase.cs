namespace Wandao.Domain;

/// <summary>
/// Executes previously dispatched society tasks after all daily domain settlements.
/// This is deliberately sequential: task effects must observe the same day's completed
/// population, agriculture, economy, construction, governance and health results.
/// </summary>
public sealed class TaskDailyPhase : IWorldSequentialTickPhase<IntegratedWorldState>
{
    public string PhaseId => "tasks";
    public int Order => 8;
    public IReadOnlyList<string> DependsOn => ["society"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        ExecuteWithEvents(candidate, context).State;

    public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var people = candidate.Society.People
            .Select(person => person with { Energy = person.Energy > 0 ? Math.Min(100, person.Energy + 1) : 0 })
            .ToList();
        var households = candidate.Society.Households.ToList();
        var regions = candidate.Society.Regions.ToList();
        var tasks = candidate.Society.Tasks.ToDictionary(task => task.Id, StringComparer.Ordinal);
        var completed = candidate.Society.CompletedTaskIds.ToHashSet(StringComparer.Ordinal);
        ValidateGraph(tasks, completed);
        var assignments = candidate.TaskAssignmentItems.ToList();
        var land = candidate.LandItems.ToList();
        var health = candidate.HealthItems.ToList();
        var migrationRecords = candidate.MigrationRecordItems.ToList();
        var accounts = candidate.EconomicAccountItems;
        var ledger = candidate.EconomicLedgerItems;
        var inventories = candidate.EconomicInventoryItems.ToList();
        var eventRecords = candidate.EventItems.ToList();
        var emitted = new List<WorldEvent>();
        var occupied = candidate.ProjectItems
            .Where(project => !project.Defaulted && project.Progress < 100)
            .SelectMany(project => project.WorkerIds ?? [])
            .ToHashSet(StringComparer.Ordinal);
        foreach (var traveler in candidate.WorldTravelItems.Where(item =>
            item.Status is WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted))
            foreach (var actorId in traveler.ActorIds) occupied.Add(actorId);

        int HouseholdIndex(string id) => households.FindIndex(item => item.Id == id);
        int RegionIndex(string id) => regions.FindIndex(item => item.Id == id);
        int PersonIndex(string id) => people.FindIndex(item => item.Id == id);
        void Emit(SocietyTask task, string outcome, string type, string detail)
        {
            var id = $"tick:{context.TickId}:task:{task.Id}:{outcome}";
            var item = new WorldEvent(id, context.Day, type, task.Id, detail);
            emitted.Add(item);
            eventRecords.Add(new WorldEventRecord(id, context.Day.Value, type, detail, task.Id));
        }
        void SetAssignment(int index, SocietyTaskAssignment value) => assignments[index] = value;
        (int Children, int Adults, int Elders) SplitCohorts(Household home, int splitPopulation)
        {
            var children = Math.Clamp(home.ChildCount, 0, home.Population);
            var elders = Math.Clamp(home.ElderCount, 0, home.Population - children);
            var adults = home.Population - children - elders;
            var groups = new[] { children, adults, elders };
            var allocations = groups.Select(value =>
                (int)((long)value * splitPopulation / Math.Max(1, home.Population))).ToArray();
            var remaining = splitPopulation - allocations.Sum();
            var remainders = groups.Select((value, index) => new
            {
                Index = index,
                Remainder = (long)value * splitPopulation % Math.Max(1, home.Population)
            }).OrderByDescending(item => item.Remainder).ThenBy(item => item.Index).ToArray();
            foreach (var item in remainders)
            {
                if (remaining == 0) break;
                if (allocations[item.Index] < groups[item.Index])
                {
                    allocations[item.Index]++;
                    remaining--;
                }
            }
            if (remaining != 0) throw new InvalidOperationException("家庭分户年龄结构分配失败");
            return (allocations[0], allocations[1], allocations[2]);
        }
        bool TryExecute(SocietyTask task, out string reason, out bool permanent)
        {
            reason = string.Empty;
            permanent = false;
            var actors = task.ActorIds.Select(id => people.FirstOrDefault(person => person.Id == id)).ToArray();
            if (actors.Any(person => person is null || !person.Active ||
                person.Energy <= 0 && task.Action != SocietyAction.Rest))
            {
                reason = "任务人员已离岗或精力不足";
                return false;
            }

            if (actors.Any(actor => actor!.RegionId != task.RegionId))
            {
                reason = "任务人员已离开任务所在地区";
                return false;
            }
            if (!RolesSatisfy(task.Action, actors.Cast<Person>().ToArray()))
            {
                reason = "任务人员不满足该动作的职业角色要求";
                permanent = true;
                return false;
            }

            var householdIndex = task.HouseholdId is null ? -1 : HouseholdIndex(task.HouseholdId);
            var home = householdIndex < 0 ? null : households[householdIndex];
            var regionIndex = RegionIndex(task.RegionId);
            if (regionIndex < 0)
            {
                reason = "任务来源地区不存在";
                permanent = true;
                return false;
            }
            var region = regions[regionIndex];

            switch (task.Action)
            {
                case SocietyAction.Rest:
                    var restGain = (int)Math.Clamp((long)task.Amount * 10, 10L, 100L);
                    foreach (var actor in actors)
                    {
                        var index = PersonIndex(actor!.Id);
                        people[index] = people[index] with
                        {
                            Energy = Math.Clamp(people[index].Energy + restGain, 0, 100),
                            Workload = Math.Max(0, people[index].Workload - task.Amount)
                        };
                    }
                    break;

                case SocietyAction.Harvest:
                    if (home is null) { reason = "收获任务缺少家庭"; permanent = true; return false; }
                    if (!actors.Any(actor => actor!.Role == SocietyRole.Farmer))
                    { reason = "收获任务没有农户"; permanent = true; return false; }
                    var harvested = Math.Min(task.Amount, region.FieldGrain);
                    if (harvested <= 0) { reason = "田间待收粮食不足"; return false; }
                    households[householdIndex] = home with
                    {
                        Grain = checked(home.Grain + harvested),
                        LastHarvestDay = context.Day.Value
                    };
                    regions[regionIndex] = region with { FieldGrain = region.FieldGrain - harvested };
                    break;

                case SocietyAction.Store:
                    if (home is null) { reason = "入仓任务缺少家庭"; permanent = true; return false; }
                    var storable = Math.Min(task.Amount,
                        Math.Min(Math.Max(0, home.Grain - home.Population),
                            Math.Max(0, region.Capacity - region.Warehouse)));
                    if (storable <= 0) { reason = "家庭口粮储备或地区仓储容量不足"; return false; }
                    households[householdIndex] = home with { Grain = home.Grain - storable };
                    regions[regionIndex] = region with { Warehouse = region.Warehouse + storable };
                    break;

                case SocietyAction.Transport:
                    if (string.IsNullOrWhiteSpace(task.TargetRegionId))
                    { reason = "运输任务缺少目标地区"; permanent = true; return false; }
                    var targetIndex = RegionIndex(task.TargetRegionId);
                    if (targetIndex < 0 || targetIndex == regionIndex)
                    { reason = "运输目标地区无效"; permanent = true; return false; }
                    var target = regions[targetIndex];
                    var moved = Math.Min(task.Amount,
                        Math.Min(region.Warehouse, Math.Max(0, target.Capacity - target.Warehouse)));
                    if (moved <= 0) { reason = "运输货物不足或目标仓储已满"; return false; }
                    regions[regionIndex] = region with { Warehouse = region.Warehouse - moved };
                    regions[targetIndex] = target with { Warehouse = target.Warehouse + moved };
                    break;

                case SocietyAction.Trade:
                    if (string.IsNullOrWhiteSpace(task.CommodityId) ||
                        task.BuyerAccountId is null || task.SellerAccountId is null || task.UnitPrice <= 0)
                    { reason = "交易任务缺少商品、买卖账户或价格"; permanent = true; return false; }
                    var sellerStockIndex = inventories.FindIndex(item =>
                        item.AccountId == task.SellerAccountId && item.CommodityId == task.CommodityId);
                    if (sellerStockIndex < 0 || inventories[sellerStockIndex].Quantity < task.Amount)
                    { reason = "卖方商品库存不足"; return false; }
                    long total;
                    try { total = checked((long)task.Amount * task.UnitPrice); }
                    catch (OverflowException) { reason = "交易金额溢出"; permanent = true; return false; }
                    var transfer = EconomicLedgerEngine.Transfer(
                        accounts, ledger, $"task:{task.Id}:trade:{context.Day.Value}",
                        context.Day.Value, task.BuyerAccountId, task.SellerAccountId,
                        total, "society_task_trade", task.Id);
                    if (!transfer.Success) { reason = transfer.RejectionReason ?? "交易付款失败"; return false; }
                    accounts = transfer.Accounts;
                    ledger = transfer.Entries;
                    inventories[sellerStockIndex] = inventories[sellerStockIndex] with
                    {
                        Quantity = inventories[sellerStockIndex].Quantity - task.Amount
                    };
                    var buyerStockIndex = inventories.FindIndex(item =>
                        item.AccountId == task.BuyerAccountId && item.CommodityId == task.CommodityId);
                    if (buyerStockIndex >= 0)
                        inventories[buyerStockIndex] = inventories[buyerStockIndex] with
                        {
                            Quantity = checked(inventories[buyerStockIndex].Quantity + task.Amount)
                        };
                    else
                        inventories.Add(new EconomicInventory(task.BuyerAccountId, task.CommodityId, task.Amount));
                    break;

                case SocietyAction.AssessTax:
                case SocietyAction.Relief:
                    if (home is null || home.EconomicAccountId is null || region.TreasuryAccountId is null)
                    { reason = "税收或救济任务缺少家庭账户或地区财政账户"; permanent = true; return false; }
                    var debit = task.Action == SocietyAction.AssessTax
                        ? home.EconomicAccountId : region.TreasuryAccountId;
                    var credit = task.Action == SocietyAction.AssessTax
                        ? region.TreasuryAccountId : home.EconomicAccountId;
                    var fiscal = EconomicLedgerEngine.Transfer(
                        accounts, ledger, $"task:{task.Id}:fiscal:{context.Day.Value}",
                        context.Day.Value, debit, credit, task.Amount,
                        task.Action == SocietyAction.AssessTax ? "society_task_tax" : "society_task_relief",
                        task.Id);
                    if (!fiscal.Success) { reason = fiscal.RejectionReason ?? "财政结算失败"; return false; }
                    accounts = fiscal.Accounts;
                    ledger = fiscal.Entries;
                    break;

                case SocietyAction.Migrate:
                    if (home is null || string.IsNullOrWhiteSpace(task.TargetRegionId) ||
                        !candidate.Society.Regions.Any(item => item.Id == task.TargetRegionId) ||
                        task.TargetRegionId == home.RegionId)
                    { reason = "迁徙任务缺少有效家庭或目标地区"; permanent = true; return false; }
                    households[householdIndex] = home with { RegionId = task.TargetRegionId };
                    migrationRecords.Add(new MigrationRecord(
                        $"migration:{task.Id}:{context.Day.Value}", home.Id, home.RegionId,
                        task.TargetRegionId, context.Day.Value, home.Population,
                        task.RouteDanger, Math.Max(1, home.Population / 10)));
                    for (var index = 0; index < people.Count; index++)
                        if (people[index].HouseholdId == home.Id)
                            people[index] = people[index] with { RegionId = task.TargetRegionId };
                    var healthIndex = health.FindIndex(item => item.HouseholdId == home.Id);
                    if (healthIndex >= 0)
                        health[healthIndex] = health[healthIndex] with
                        {
                            DiseaseBurden = Math.Clamp(health[healthIndex].DiseaseBurden + task.RouteDanger / 10, 0, 100)
                        };
                    break;

                case SocietyAction.SplitHousehold:
                    if (home is null) { reason = "分户任务缺少原家庭"; permanent = true; return false; }
                    var newHouseholdId = task.NewHouseholdId ?? task.Id + ":household";
                    if (households.Any(item => item.Id == newHouseholdId))
                    { reason = "新家庭编号已经存在"; permanent = true; return false; }
                    if (actors.Length == 0 || actors.Any(actor => actor!.HouseholdId != home.Id) ||
                        actors.Length >= home.Population)
                    { reason = "分户人员必须属于原家庭且分户后原家庭仍有人口"; permanent = true; return false; }
                    var cohortSplit = SplitCohorts(home, actors.Length);
                    var sourceChildren = Math.Clamp(home.ChildCount, 0, home.Population);
                    var sourceElders = Math.Clamp(home.ElderCount, 0, home.Population - sourceChildren);
                    var sourceAdults = home.Population - sourceChildren - sourceElders;
                    var grainSplit = (int)((long)home.Grain * actors.Length / Math.Max(1, home.Population));
                    string? newEconomicAccountId = null;
                    if (home.EconomicAccountId is not null)
                    {
                        var parentAccount = accounts.First(account => account.Id == home.EconomicAccountId);
                        newEconomicAccountId = newHouseholdId + ":cash";
                        if (accounts.Any(account => account.Id == newEconomicAccountId))
                        { reason = "新家庭经济账户编号已经存在"; permanent = true; return false; }
                        var positiveShare = parentAccount.Balance > 0
                            ? (long)((decimal)parentAccount.Balance * actors.Length / home.Population)
                            : 0L;
                        var debtShare = parentAccount.Balance < 0
                            ? (long)(Math.Abs((decimal)parentAccount.Balance) * actors.Length / home.Population)
                            : 0L;
                        var creditShare = (long)((decimal)parentAccount.CreditLimit *
                            actors.Length / home.Population);
                        accounts = accounts.Select(account => account.Id == parentAccount.Id
                            ? account with { CreditLimit = parentAccount.CreditLimit - creditShare }
                            : account).Append(new EconomicAccount(
                                newEconomicAccountId, newHouseholdId, EconomicAccountKind.Household,
                                parentAccount.CurrencyCode, 0, CreditLimit: creditShare)).ToArray();
                        if (positiveShare > 0)
                        {
                            var splitTransfer = EconomicLedgerEngine.Transfer(
                                accounts, ledger,
                                $"task:{task.Id}:household-cash:{context.Day.Value}",
                                context.Day.Value, home.EconomicAccountId, newEconomicAccountId,
                                positiveShare, "household_split_asset", task.Id);
                            if (!splitTransfer.Success)
                            { reason = splitTransfer.RejectionReason ?? "分户资金划转失败"; return false; }
                            accounts = splitTransfer.Accounts;
                            ledger = splitTransfer.Entries;
                        }
                        if (debtShare > 0)
                        {
                            var splitDebt = EconomicLedgerEngine.Transfer(
                                accounts, ledger,
                                $"task:{task.Id}:household-debt:{context.Day.Value}",
                                context.Day.Value, newEconomicAccountId, home.EconomicAccountId,
                                debtShare, "household_split_liability", task.Id);
                            if (!splitDebt.Success)
                            { reason = splitDebt.RejectionReason ?? "分户债务划转失败"; return false; }
                            accounts = splitDebt.Accounts;
                            ledger = splitDebt.Entries;
                        }
                    }
                    households[householdIndex] = home with
                    {
                        Population = home.Population - actors.Length,
                        Grain = home.Grain - grainSplit,
                        ChildCount = sourceChildren - cohortSplit.Children,
                        AdultCount = sourceAdults - cohortSplit.Adults,
                        ElderCount = sourceElders - cohortSplit.Elders
                    };
                    var newHome = home with
                    {
                        Id = newHouseholdId,
                        Population = actors.Length,
                        Grain = grainSplit,
                        Farmland = 0,
                        CultivatedArea = 0,
                        HasLandRight = false,
                        LandQuality = 50,
                        OwnerId = actors[0]!.Id,
                        ChildCount = cohortSplit.Children,
                        AdultCount = cohortSplit.Adults,
                        ElderCount = cohortSplit.Elders,
                        LastTaxDay = context.Day.Value,
                        LastHarvestDay = 0,
                        EconomicAccountId = newEconomicAccountId,
                        ParentHouseholdId = home.Id
                    };
                    households.Add(newHome);
                    foreach (var actor in actors)
                    {
                        var index = PersonIndex(actor!.Id);
                        people[index] = people[index] with { HouseholdId = newHouseholdId };
                    }
                    var parentHealthIndex = health.FindIndex(item => item.HouseholdId == home.Id);
                    if (parentHealthIndex >= 0)
                        health.Add(health[parentHealthIndex] with { HouseholdId = newHouseholdId });
                    break;

                case SocietyAction.TransferLand:
                    if (task.ParcelId is null || task.TargetOwnerId is null)
                    { reason = "土地转让任务缺少地块或受让家庭"; permanent = true; return false; }
                    var parcelIndex = land.FindIndex(item => item.Id == task.ParcelId);
                    if (parcelIndex < 0 || !households.Any(item =>
                        item.Id == task.TargetOwnerId && item.RegionId == land[parcelIndex].RegionId))
                    { reason = "土地或同地区受让家庭不存在"; permanent = true; return false; }
                    if (land[parcelIndex].ReservedByProjectId is not null)
                    { reason = "建设占用地块不能转让"; return false; }
                    if (home is null || land[parcelIndex].Title != LandTitle.Private ||
                        land[parcelIndex].OwnerId != home.Id)
                    { reason = "土地转让必须由登记的私人地权家庭发起"; permanent = true; return false; }
                    land[parcelIndex] = land[parcelIndex] with { OwnerId = task.TargetOwnerId };
                    break;

                case SocietyAction.TrainSkill:
                    if (task.TrainingSkill is null || actors.Length < 2 ||
                        actors[0]!.SkillRank(task.TrainingSkill.Value) < 1)
                    { reason = "训练任务缺少合格师者或训练技能"; permanent = true; return false; }
                    foreach (var actor in actors)
                    {
                        var index = PersonIndex(actor!.Id);
                        var person = people[index];
                        var skills = (person.Skills ?? new Dictionary<SocietySkill, int>())
                            .ToDictionary(pair => pair.Key, pair => pair.Value);
                        if (person.Id != actors[0]!.Id)
                            skills[task.TrainingSkill.Value] = Math.Clamp(
                                skills.GetValueOrDefault(task.TrainingSkill.Value) + task.Amount, 0, 100);
                        people[index] = person with
                        {
                            Skills = skills,
                            Energy = Math.Max(0, person.Energy - 2),
                            Experience = checked(person.Experience + (person.Id == actors[0]!.Id ? 0 : task.Amount))
                        };
                    }
                    break;

                default:
                    reason = "未实现的任务动作：" + task.Action;
                    permanent = true;
                    return false;
            }

            foreach (var actor in actors)
            {
                var index = PersonIndex(actor!.Id);
                if (task.Action is not SocietyAction.Rest and not SocietyAction.TrainSkill)
                    people[index] = people[index] with
                    {
                        Energy = Math.Max(0, people[index].Energy - Math.Max(1, task.RouteCost / 2 + 1)),
                        Workload = checked(people[index].Workload + task.Amount)
                    };
            }
            return true;
        }

        // Finish tasks assigned on an earlier day. New assignments never execute on their dispatch day.
        for (var index = 0; index < assignments.Count; index++)
        {
            var assignment = assignments[index];
            if (assignment.Status is not (TaskAssignmentStatus.Assigned or
                TaskAssignmentStatus.InProgress or TaskAssignmentStatus.Deferred) ||
                assignment.AssignedDay >= context.Day.Value)
                continue;
            if (!tasks.TryGetValue(assignment.TaskId, out var task) || completed.Contains(task.Id))
                continue;

            var unavailableActor = assignment.ActorIds.Any(actorId =>
            {
                var person = people.FirstOrDefault(item => item.Id == actorId);
                return person is null || !IsEligible(person, task,
                    candidate.PersonProfileItems, occupied);
            });
            if (unavailableActor)
            {
                var requiredRole = RequiredRole(task.Action);
                var requiredSkill = task.Action == SocietyAction.TrainSkill
                    ? task.TrainingSkill : RequiredSkill(task.Action);
                var replacements = people.Where(person =>
                        IsEligible(person, task, candidate.PersonProfileItems, occupied) &&
                        (requiredRole is null || person.Role == requiredRole))
                    .OrderByDescending(person => requiredSkill is null ? 0 : person.SkillRank(requiredSkill.Value))
                    .ThenByDescending(person => candidate.PersonProfileItems
                        .FirstOrDefault(profile => profile.PersonId == person.Id)?.Employment == EmploymentStatus.Unemployed ? 1 : 0)
                    .ThenByDescending(person => candidate.PersonProfileItems
                        .FirstOrDefault(profile => profile.PersonId == person.Id)?.Health ?? 100)
                    .ThenByDescending(person => person.Energy)
                    .ThenBy(person => person.Workload)
                    .ThenBy(person => person.Id, StringComparer.Ordinal)
                    .Take(assignment.ActorIds.Count).ToArray();
                if (replacements.Length != assignment.ActorIds.Count ||
                    !RolesSatisfy(task.Action, replacements))
                {
                    SetAssignment(index, assignment with
                    {
                        Status = TaskAssignmentStatus.Deferred,
                        RemainingTravelDays = 0,
                        Note = "原分派人员不可用，等待满足健康、技能和精力要求的替补人员",
                        AttemptCount = checked(assignment.AttemptCount + 1)
                    });
                    Emit(task, "deferred", "society_task_deferred",
                        $"任务 {task.Id} 暂缓：没有满足条件的替补人员");
                    continue;
                }

                var replacementIds = replacements.Select(person => person.Id).ToArray();
                task = task with { ActorIds = replacementIds };
                tasks[task.Id] = task;
                assignment = assignment with
                {
                    ActorIds = replacementIds,
                    AssignedDay = context.Day.Value,
                    Status = task.TravelDays > 0
                        ? TaskAssignmentStatus.InProgress : TaskAssignmentStatus.Assigned,
                    RemainingTravelDays = task.TravelDays,
                    Note = "已根据人员健康、技能、精力和工作负荷重新分派",
                    AttemptCount = checked(assignment.AttemptCount + 1)
                };
                SetAssignment(index, assignment);
                Emit(task, "reassigned", "society_task_reassigned",
                    $"任务 {task.Id} 已重新分派给 {string.Join(",", replacementIds)}");
                continue;
            }

            if (assignment.RemainingTravelDays > 1)
            {
                SetAssignment(index, assignment with
                {
                    Status = TaskAssignmentStatus.InProgress,
                    RemainingTravelDays = assignment.RemainingTravelDays - 1
                });
                foreach (var actorId in assignment.ActorIds)
                {
                    occupied.Add(actorId);
                    var personIndex = PersonIndex(actorId);
                    if (personIndex >= 0)
                        people[personIndex] = people[personIndex] with
                        {
                            Energy = Math.Max(0, people[personIndex].Energy - 1)
                        };
                }
                continue;
            }

            var constructionConflict = assignment.ActorIds.Any(occupied.Contains);
            if (constructionConflict)
            {
                SetAssignment(index, assignment with
                {
                    Status = TaskAssignmentStatus.Deferred,
                    RemainingTravelDays = 0,
                    Note = "人员已被未完工建设项目占用"
                });
                Emit(task, "deferred", "society_task_deferred",
                    $"任务 {task.Id} 暂缓：人员已被建设项目占用");
                continue;
            }

            var exhausted = task.Action != SocietyAction.Rest &&
                assignment.ActorIds.Any(actorId =>
                {
                    var personIndex = PersonIndex(actorId);
                    return personIndex < 0 || people[personIndex].Energy <= 0;
                });
            if (exhausted)
            {
                SetAssignment(index, assignment with
                {
                    Status = TaskAssignmentStatus.Deferred,
                    RemainingTravelDays = 0,
                    Note = "人员精力耗尽，等待休息后重试",
                    AttemptCount = checked(assignment.AttemptCount + 1)
                });
                Emit(task, "deferred", "society_task_deferred",
                    $"任务 {task.Id} 暂缓：人员精力耗尽，等待休息后重试");
                continue;
            }

            if (TryExecute(task, out var reason, out var permanent))
            {
                foreach (var actorId in assignment.ActorIds) occupied.Add(actorId);
                completed.Add(task.Id);
                SetAssignment(index, assignment with
                {
                    Status = TaskAssignmentStatus.Completed,
                    RemainingTravelDays = 0,
                    Note = "执行完成",
                    AttemptCount = checked(assignment.AttemptCount + 1)
                });
                Emit(task, "completed", "society_task_completed",
                    $"任务 {task.Id} 已执行完成：{task.Action}");
            }
            else
            {
                SetAssignment(index, assignment with
                {
                    Status = permanent ? TaskAssignmentStatus.Failed : TaskAssignmentStatus.Deferred,
                    RemainingTravelDays = 0,
                    Note = reason,
                    AttemptCount = checked(assignment.AttemptCount + 1)
                });
                Emit(task, permanent ? "failed" : "deferred",
                    permanent ? "society_task_failed" : "society_task_deferred",
                    $"任务 {task.Id} 执行未完成：{reason}");
            }
        }

        // Active travel and assignments reserve their actors for this day.
        foreach (var assignment in assignments.Where(item =>
            item.Status is TaskAssignmentStatus.Assigned or TaskAssignmentStatus.InProgress))
            if (assignment.AssignedDay == context.Day.Value || assignment.RemainingTravelDays > 0)
                foreach (var actorId in assignment.ActorIds) occupied.Add(actorId);

        foreach (var task in candidate.Society.Tasks
            .OrderByDescending(item => item.Priority)
            .ThenBy(item => item.Id, StringComparer.Ordinal))
        {
            if (completed.Contains(task.Id)) continue;
            var existing = assignments.FindIndex(item => item.TaskId == task.Id);
            if (existing >= 0)
                continue;
            if ((task.DependsOn ?? []).Any(dependency => !completed.Contains(dependency)))
                continue;
            if (task.ActorIds.Count == 0 ||
                task.Action == SocietyAction.TrainSkill && task.ActorIds.Count < 2 ||
                task.Action == SocietyAction.TrainSkill && task.TrainingSkill is null)
                continue;
            if (!ResourcesAvailable(task, households, regions, inventories, accounts))
                continue;
            var actorCount = task.ActorIds.Count;
            var requiredRole = RequiredRole(task.Action);
            var requiredSkill = RequiredSkill(task.Action);
            var selected = people.Where(person =>
                    IsEligible(person, task, candidate.PersonProfileItems, occupied) &&
                    (requiredRole is null || person.Role == requiredRole))
                .OrderByDescending(person => requiredSkill is null ? 0 : person.SkillRank(requiredSkill.Value))
                .ThenByDescending(person => candidate.PersonProfileItems
                    .FirstOrDefault(profile => profile.PersonId == person.Id)?.Employment == EmploymentStatus.Unemployed ? 1 : 0)
                .ThenByDescending(person => task.ActorIds.Contains(person.Id, StringComparer.Ordinal))
                .ThenByDescending(person => candidate.PersonProfileItems
                    .FirstOrDefault(profile => profile.PersonId == person.Id)?.Health ?? 100)
                .ThenByDescending(person => person.Energy)
                .ThenBy(person => person.Workload)
                .ThenBy(person => person.Id, StringComparer.Ordinal)
                .Take(actorCount).ToArray();
            if (selected.Length != actorCount || !RolesSatisfy(task.Action, selected))
                continue;
            var selectedIds = selected.Select(person => person.Id).ToArray();
            var assignedTask = task.ActorIds.SequenceEqual(selectedIds, StringComparer.Ordinal)
                ? task : task with { ActorIds = selectedIds };
            tasks[task.Id] = assignedTask;
            var assignment = new SocietyTaskAssignment(
                assignedTask.Id, context.Day.Value, assignedTask.ActorIds.ToArray(),
                assignedTask.TravelDays > 0 ? TaskAssignmentStatus.InProgress : TaskAssignmentStatus.Assigned,
                "已分派，等待下一日执行",
                assignedTask.TravelDays, 0);
            if (existing >= 0) assignments[existing] = assignment;
            else assignments.Add(assignment);
            foreach (var actorId in assignedTask.ActorIds) occupied.Add(actorId);
            Emit(assignedTask, "assigned", "society_task_assigned",
                $"任务 {assignedTask.Id} 已分派给 {string.Join(",", assignedTask.ActorIds)}");
        }

        var next = candidate with
        {
            Society = candidate.Society with
            {
                People = people.ToArray(),
                Tasks = candidate.Society.Tasks.Select(item => tasks[item.Id]).ToArray(),
                Households = households.ToArray(),
                Regions = regions.ToArray(),
                CompletedTaskIds = completed.OrderBy(id => id, StringComparer.Ordinal).ToArray()
            },
            Land = land.ToArray(),
            Health = health.ToArray(),
            EconomicAccounts = accounts,
            EconomicLedger = ledger,
            EconomicInventories = inventories.ToArray(),
            TaskAssignments = assignments.ToArray(),
            MigrationRecords = migrationRecords.ToArray(),
            Events = eventRecords.ToArray()
        };
        next = WorldTransactionEngine.SyncLand(next);
        return (next, emitted.AsReadOnly());
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:tasks", context.Day,
            "task_execution_settled", "tasks", "已完成任务执行、迁徙、分户、资源结算与新任务分派")
    ];

    private static void ValidateGraph(
        IReadOnlyDictionary<string, SocietyTask> tasks,
        ISet<string> completed)
    {
        var visiting = new HashSet<string>(StringComparer.Ordinal);
        var visited = new HashSet<string>(StringComparer.Ordinal);
        void Visit(string id)
        {
            if (completed.Contains(id) || visited.Contains(id)) return;
            if (!tasks.TryGetValue(id, out var task))
                throw new InvalidOperationException("任务依赖不存在且未完成：" + id);
            if (!visiting.Add(id))
                throw new InvalidOperationException("任务依赖存在循环：" + id);
            foreach (var dependency in task.DependsOn ?? []) Visit(dependency);
            visiting.Remove(id);
            visited.Add(id);
        }
        foreach (var id in tasks.Keys.OrderBy(value => value, StringComparer.Ordinal))
            Visit(id);
    }

    private static bool IsEligible(
        Person person,
        SocietyTask task,
        IReadOnlyList<PersonLifeProfile> profiles,
        ISet<string> occupied)
    {
        var profile = profiles.FirstOrDefault(item => item.PersonId == person.Id);
        return person.Active && person.RegionId == task.RegionId &&
            !occupied.Contains(person.Id) &&
            (person.Energy > 0 || task.Action == SocietyAction.Rest) &&
            (profile is null || profile.DeathDay is null && profile.Health >= 20 &&
                profile.Employment != EmploymentStatus.Retired);
    }

    private static SocietyRole? RequiredRole(SocietyAction action) => action switch
    {
        SocietyAction.Harvest or SocietyAction.Store => SocietyRole.Farmer,
        SocietyAction.Transport => SocietyRole.Carrier,
        SocietyAction.Trade => SocietyRole.Merchant,
        SocietyAction.AssessTax or SocietyAction.Relief => SocietyRole.Official,
        _ => null
    };

    private static SocietySkill? RequiredSkill(SocietyAction action) => action switch
    {
        SocietyAction.Harvest or SocietyAction.Store => SocietySkill.Agriculture,
        SocietyAction.Transport => SocietySkill.Logistics,
        SocietyAction.Trade => SocietySkill.Commerce,
        SocietyAction.AssessTax => SocietySkill.Governance,
        SocietyAction.Relief => SocietySkill.PublicHealth,
        _ => null
    };

    private static bool ResourcesAvailable(
        SocietyTask task,
        IReadOnlyList<Household> households,
        IReadOnlyList<Region> regions,
        IReadOnlyList<EconomicInventory> inventories,
        IReadOnlyList<EconomicAccount> accounts)
    {
        var region = regions.FirstOrDefault(item => item.Id == task.RegionId);
        var home = task.HouseholdId is null ? null :
            households.FirstOrDefault(item => item.Id == task.HouseholdId);
        if (region is null) return false;
        return task.Action switch
        {
            SocietyAction.Harvest => region.FieldGrain > 0 && home is not null,
            SocietyAction.Store => home is not null && home.Grain > home.Population &&
                region.Warehouse < region.Capacity,
            SocietyAction.Transport => region.Warehouse > 0 &&
                task.TargetRegionId is not null &&
                regions.Any(target => target.Id == task.TargetRegionId && target.Warehouse < target.Capacity),
            SocietyAction.Trade => task.SellerAccountId is not null &&
                task.BuyerAccountId is not null && task.CommodityId is not null &&
                inventories.Any(item => item.AccountId == task.SellerAccountId &&
                    item.CommodityId == task.CommodityId && item.Quantity > 0) &&
                accounts.Any(account => account.Id == task.BuyerAccountId && account.Active &&
                    (decimal)account.Balance + account.CreditLimit >= (decimal)task.Amount * task.UnitPrice),
            SocietyAction.AssessTax => home?.EconomicAccountId is not null &&
                accounts.Any(account => account.Id == home.EconomicAccountId && account.Balance > 0),
            SocietyAction.Relief => region.TreasuryAccountId is not null &&
                accounts.Any(account => account.Id == region.TreasuryAccountId && account.Balance > 0),
            SocietyAction.SplitHousehold => home is not null && task.ActorIds.Count < home.Population,
            SocietyAction.TransferLand => task.ParcelId is not null && task.TargetOwnerId is not null,
            SocietyAction.TrainSkill => task.TrainingSkill is not null && task.ActorIds.Count >= 2,
            _ => true
        };
    }

    private static bool RolesSatisfy(SocietyAction action, IReadOnlyList<Person> actors)
    {
        var requiredRole = action switch
        {
            SocietyAction.Harvest or SocietyAction.Store => SocietyRole.Farmer,
            SocietyAction.Transport => SocietyRole.Carrier,
            SocietyAction.Trade => SocietyRole.Merchant,
            SocietyAction.AssessTax or SocietyAction.Relief => SocietyRole.Official,
            _ => (SocietyRole?)null
        };
        return requiredRole is null || actors.Any(actor => actor.Role == requiredRole);
    }
}
