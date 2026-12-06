using System.Collections.ObjectModel;

namespace Wandao.Domain;

public enum LandUse { Farmland, Residential, Market, Industry, Education, Healthcare, Defense, ConstructionSite, Wilderness }
public enum LandTitle { Private, Communal, Crown }
public enum SocietyRole { Farmer, Merchant, Carrier, Official }
public enum SocietyAction { Harvest, Store, Transport, Trade, AssessTax, Relief, Rest, Migrate, SplitHousehold, TransferLand, TrainSkill }
public enum SocietySkill { Agriculture, Commerce, Logistics, Governance, Medicine, Anatomy, Physiology, Herbalism, Acupuncture, PublicHealth, Construction, Fortification, Tactics, Engineering, Craftsmanship }
public enum BuildingType { Granary, Workshop, Academy, Infirmary, Wall, Fortress, Castle, City }
public enum DomainWorldIntentType { StartConstruction, AdvanceConstruction, CommissionConstruction, RectifyConstruction, RepairBuilding, UpgradeBuilding, TransferLand, ChangeLandUse, ScheduleSocietyTask, AllocatePersonSkills, ManageEconomy }

public sealed record LandParcel(
    string Id, string RegionId, int Area, int Quality, string OwnerId,
    LandUse Use = LandUse.Farmland, LandTitle Title = LandTitle.Private,
    int Irrigation = 0, string? ReservedByProjectId = null, long MarketValue = 0);

public sealed record ResourceStock(string RegionId, IReadOnlyDictionary<string, int> Items);
public sealed record HealthRecord(string HouseholdId, int DiseaseBurden = 10, int Sanitation = 50, int Nutrition = 60, int LastOutbreakDay = 0, int LastUpdatedDay = 0);
public sealed record Contractor(string Id, string RegionId, string Name, IReadOnlyDictionary<string, int> Skills, int AvailableLabor, int Reputation = 50, bool Active = true, string? AccountId = null);
public sealed record WorldEventRecord(string Id, int Day, string Type, string Summary, string? SubjectId = null);

public sealed record Person(
    string Id, string Name, SocietyRole Role, string RegionId = "river",
    string? HouseholdId = null, int Skill = 1, int Energy = 10, int Experience = 0,
    int Level = 1, bool Active = true, int Workload = 0,
    IReadOnlyDictionary<SocietySkill, int>? Skills = null, string? EconomicAccountId = null)
{
    public int SkillRank(SocietySkill skill) => Skills?.GetValueOrDefault(skill) ?? 0;
    public Person AllocateSkills(IReadOnlyDictionary<SocietySkill, int> allocation)
    {
        var budget = 3 + Level * 2 + Experience / 5;
        if (allocation.Any(x => x.Value < 0 || x.Value > 100) || allocation.Values.Sum() > budget)
            throw new InvalidOperationException("技能类别、等级或技能点预算不合法");
        return this with { Skills = new ReadOnlyDictionary<SocietySkill, int>(new Dictionary<SocietySkill, int>(allocation)) };
    }
}

public sealed record Household(
    string Id, string RegionId, int Population = 5, int Grain = 20,
    int Farmland = 2, int TaxRate = 10, int LastHarvestDay = 0,
    int LastTaxDay = 0, string OwnerId = "household", int AgeYears = 30,
    int ChildCount = 0, int AdultCount = 0, int ElderCount = 0,
    int LandQuality = 50, int CultivatedArea = 2, bool HasLandRight = true,
    string? EconomicAccountId = null, string? ParentHouseholdId = null);

public sealed record Region(
    string Id, string Name, int Warehouse = 100, int Capacity = 200,
    int Market = 0, int FieldGrain = 0, int BasePrice = 10, int Price = 10,
    int TransportCost = 2, int Treasury = 100, int Order = 60,
    int DemandBonus = 0, int Competition = 1, int StorageProtection = 0,
    int ConstructionDemand = 0, string? TreasuryAccountId = null,
    string? FiscalExpenseAccountId = null, int HousingDemand = 0,
    int HousingPrice = 100, int WageIndex = 100,
    int LaborSupply = 0, int LaborDemand = 0,
    int MigrationInflow = 0, int MigrationOutflow = 0,
    int LandDemand = 0, int LandPriceIndex = 100);

public sealed record SocietyTask(
    string Id, SocietyAction Action, IReadOnlyList<string> ActorIds,
    string RegionId, string? HouseholdId = null, string? TargetRegionId = null,
    int Amount = 1, int Priority = 0, IReadOnlyList<string>? DependsOn = null,
    SocietySkill? TrainingSkill = null, int RouteCost = 0, int RouteToll = 0,
    int RouteDanger = 0, int TravelDays = 0, string? ParcelId = null,
    string? TargetOwnerId = null, string? NewHouseholdId = null,
    string? CommodityId = null, string? BuyerAccountId = null,
    string? SellerAccountId = null, int UnitPrice = 0);

public sealed record Building(string Id, string RegionId, BuildingType Type, int Level = 1, int Condition = 100);
public sealed record ConstructionProject(
    string Id, string RegionId, BuildingType Type, int Progress = 0,
    bool Delegated = false, IReadOnlyDictionary<SocietySkill, int>? ContractorSkills = null,
    bool MaterialsCommitted = false, string? LandParcelId = null,
    string? ContractorId = null, IReadOnlyList<string>? WorkerIds = null,
    int ContractTotal = 0, int ContractPaid = 0, int QualityScore = 100,
    bool Defaulted = false, int ContractStartDay = 0, int ContractDueDay = 0,
    int? DefaultedDay = null, int PenaltyAmount = 0,
    int RectificationAttempts = 0, bool RectificationRequired = false,
    bool QualityAccepted = false);

public sealed record SocietyState(
    int Day, IReadOnlyList<Person> People, IReadOnlyList<Household> Households,
    IReadOnlyList<Region> Regions, IReadOnlyList<SocietyTask> Tasks,
    IReadOnlyList<string> CompletedTaskIds, int WeatherSeed = 1,
    int TaxCost = 1, int Version = 1, int CouplingVersion = 1);

public sealed record IntegratedWorldState(
    SocietyState Society,
    IReadOnlyList<LandParcel>? Land = null,
    IReadOnlyList<Building>? Buildings = null,
    IReadOnlyList<ConstructionProject>? Projects = null,
    IReadOnlyList<ResourceStock>? Stocks = null,
    IReadOnlyList<HealthRecord>? Health = null,
    IReadOnlyList<Contractor>? Contractors = null,
    IReadOnlyList<WorldEventRecord>? Events = null,
    int SchemaVersion = 3,
    WorldMapState? Map = null,
    WorldEnvironmentState? Environment = null,
    IReadOnlyList<EconomicAccount>? EconomicAccounts = null,
    IReadOnlyList<EconomicLedgerEntry>? EconomicLedger = null,
    IReadOnlyList<EconomicInventory>? EconomicInventories = null,
    IReadOnlyList<MarketOrder>? MarketOrders = null,
    IReadOnlyList<LandLeaseContract>? LandLeases = null,
    IReadOnlyList<EconomicDebtContract>? EconomicDebts = null,
    IReadOnlyList<CultivationProfile>? CultivationProfiles = null,
    IReadOnlyList<SocietyTaskAssignment>? TaskAssignments = null,
    IReadOnlyList<PersonLifeProfile>? PersonProfiles = null,
    IReadOnlyList<FamilyUnion>? FamilyUnions = null,
    IReadOnlyList<InheritanceRecord>? InheritanceRecords = null,
    IReadOnlyList<EmploymentContract>? EmploymentContracts = null,
    IReadOnlyList<RegionalLaborMarket>? LaborMarkets = null,
    IReadOnlyList<MedicalTreatment>? MedicalTreatments = null,
    IReadOnlyList<MigrationRecord>? MigrationRecords = null,
    IReadOnlyList<InheritedInventoryRecord>? InheritedInventories = null,
    IReadOnlyList<WorldTravelRecord>? WorldTravels = null) : IWorldState<IntegratedWorldState>
{
    public IntegratedWorldState DeepClone() => this with
    {
        Society = Society with
        {
            People = Society.People.Select(person => person with
            {
                Skills = person.Skills is null
                    ? null
                    : new ReadOnlyDictionary<SocietySkill, int>(person.Skills.ToDictionary(pair => pair.Key, pair => pair.Value))
            }).ToArray(),
            Households = Society.Households.ToArray(),
            Regions = Society.Regions.ToArray(),
            Tasks = Society.Tasks.Select(task => task with
            {
                ActorIds = task.ActorIds.ToArray(),
                DependsOn = task.DependsOn?.ToArray()
            }).ToArray(),
            CompletedTaskIds = Society.CompletedTaskIds.ToArray()
        },
        Land = LandItems.ToArray(),
        Buildings = BuildingItems.ToArray(),
        Projects = ProjectItems.Select(project => project with
        {
            ContractorSkills = project.ContractorSkills is null
                ? null
                : new ReadOnlyDictionary<SocietySkill, int>(project.ContractorSkills.ToDictionary(pair => pair.Key, pair => pair.Value)),
            WorkerIds = project.WorkerIds?.ToArray()
        }).ToArray(),
        Stocks = StockItems.Select(stock => stock with
        {
            Items = new ReadOnlyDictionary<string, int>(stock.Items.ToDictionary(pair => pair.Key, pair => pair.Value, StringComparer.Ordinal))
        }).ToArray(),
        Health = HealthItems.ToArray(),
        Contractors = ContractorItems.Select(contractor => contractor with
        {
            Skills = new ReadOnlyDictionary<string, int>(contractor.Skills.ToDictionary(pair => pair.Key, pair => pair.Value, StringComparer.Ordinal))
        }).ToArray(),
        Events = EventItems.ToArray(),
        EconomicAccounts = EconomicAccountItems.ToArray(),
        EconomicLedger = EconomicLedgerItems.ToArray(),
        EconomicInventories = EconomicInventoryItems.ToArray(),
        MarketOrders = MarketOrderItems.ToArray(),
        LandLeases = LandLeaseItems.ToArray(),
        EconomicDebts = EconomicDebtItems.ToArray(),
        TaskAssignments = TaskAssignmentItems.Select(assignment => assignment with
        {
            ActorIds = assignment.ActorIds.ToArray()
        }).ToArray(),
        PersonProfiles = PersonProfileItems.ToArray(),
        FamilyUnions = FamilyUnionItems.ToArray(),
        InheritanceRecords = InheritanceRecordItems.ToArray(),
        EmploymentContracts = EmploymentContractItems.ToArray(),
        LaborMarkets = LaborMarketItems.ToArray(),
        MedicalTreatments = MedicalTreatmentItems.ToArray(),
        MigrationRecords = MigrationRecordItems.ToArray(),
        InheritedInventories = InheritedInventoryItems.ToArray(),
        WorldTravels = WorldTravelItems.Select(travel => travel with
        {
            ActorIds = travel.ActorIds.ToArray(),
            RegionPath = travel.RegionPath.ToArray(),
            RouteIds = travel.RouteIds.ToArray(),
            LegTravelDays = travel.LegTravelDays.ToArray()
        }).ToArray(),
        CultivationProfiles = CultivationProfileItems.Select(profile => profile with
        {
            Technique = profile.Technique is null ? null : profile.Technique with
            {
                Defects = profile.Technique.Defects?.ToArray()
            },
            Techniques = (profile.Techniques ?? []).Select(technique => technique with
            {
                Defects = technique.Defects?.ToArray()
            }).ToArray()
        }).ToArray(),
        Map = Map is null ? null : Map with
        {
            Nodes = Map.NodeItems.Select(node => node with { ResourceTags = node.ResourceTags?.ToArray() }).ToArray(),
            Routes = Map.RouteItems.ToArray()
        }
    };

    public IReadOnlyList<string> ValidateInvariants()
    {
        try
        {
            WorldTransactionEngine.Validate(this);
            ValidateTravelInvariants();
            return [];
        }
        catch (Exception ex)
        {
            return [ex.Message];
        }
    }

    public IReadOnlyList<LandParcel> LandItems => Land ?? [];
    public IReadOnlyList<Building> BuildingItems => Buildings ?? [];
    public IReadOnlyList<ConstructionProject> ProjectItems => Projects ?? [];
    public IReadOnlyList<ResourceStock> StockItems => Stocks ?? [];
    public IReadOnlyList<HealthRecord> HealthItems => Health ?? [];
    public IReadOnlyList<Contractor> ContractorItems => Contractors ?? [];
    public IReadOnlyList<WorldEventRecord> EventItems => Events ?? [];
    public IReadOnlyList<EconomicAccount> EconomicAccountItems => EconomicAccounts ?? [];
    public IReadOnlyList<EconomicLedgerEntry> EconomicLedgerItems => EconomicLedger ?? [];
    public IReadOnlyList<EconomicInventory> EconomicInventoryItems => EconomicInventories ?? [];
    public IReadOnlyList<MarketOrder> MarketOrderItems => MarketOrders ?? [];
    public IReadOnlyList<LandLeaseContract> LandLeaseItems => LandLeases ?? [];
    public IReadOnlyList<EconomicDebtContract> EconomicDebtItems => EconomicDebts ?? [];
    public IReadOnlyList<CultivationProfile> CultivationProfileItems => CultivationProfiles ?? [];
    public IReadOnlyList<SocietyTaskAssignment> TaskAssignmentItems => TaskAssignments ?? [];
    public IReadOnlyList<PersonLifeProfile> PersonProfileItems => PersonProfiles ?? [];
    public IReadOnlyList<FamilyUnion> FamilyUnionItems => FamilyUnions ?? [];
    public IReadOnlyList<InheritanceRecord> InheritanceRecordItems => InheritanceRecords ?? [];
    public IReadOnlyList<EmploymentContract> EmploymentContractItems => EmploymentContracts ?? [];
    public IReadOnlyList<RegionalLaborMarket> LaborMarketItems => LaborMarkets ?? [];
    public IReadOnlyList<MedicalTreatment> MedicalTreatmentItems => MedicalTreatments ?? [];
    public IReadOnlyList<MigrationRecord> MigrationRecordItems => MigrationRecords ?? [];
    public IReadOnlyList<InheritedInventoryRecord> InheritedInventoryItems => InheritedInventories ?? [];
    public IReadOnlyList<WorldTravelRecord> WorldTravelItems => WorldTravels ?? [];

    private void ValidateTravelInvariants()
    {
        var ids = new HashSet<string>(StringComparer.Ordinal);
        foreach (var travel in WorldTravelItems)
        {
            if (string.IsNullOrWhiteSpace(travel.Id) || !ids.Add(travel.Id) ||
                travel.ActorIds.Count == 0 || travel.ActorIds.Distinct(StringComparer.Ordinal).Count() != travel.ActorIds.Count ||
                travel.RegionPath.Count < 2 || travel.RouteIds.Count != travel.RegionPath.Count - 1 ||
                travel.LegTravelDays.Count != travel.RouteIds.Count ||
                travel.RegionPath[0] != travel.OriginRegionId ||
                travel.RegionPath[travel.RegionPath.Count - 1] != travel.DestinationRegionId ||
                travel.CurrentLegIndex < 0 || travel.CurrentLegIndex >= travel.RegionPath.Count ||
                travel.DepartedDay < 1 || travel.LegTravelDays.Any(days => days < 1) ||
                (travel.Status == WorldTravelStatus.Arrived &&
                    (travel.CurrentLegIndex != travel.RegionPath.Count - 1 || travel.RemainingLegDays != 0)) ||
                (travel.Status is WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted &&
                    (travel.CurrentLegIndex >= travel.RegionPath.Count - 1 || travel.RemainingLegDays < 1)))
                throw new InvalidOperationException("旅行记录结构无效：" + travel.Id);

            foreach (var actorId in travel.ActorIds)
            {
                var person = Society.People.FirstOrDefault(item => item.Id == actorId);
                if (person == null)
                    throw new InvalidOperationException("旅行人员不存在：" + actorId);
                if (travel.Status is WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted &&
                    person.RegionId != travel.RegionPath[travel.CurrentLegIndex])
                    throw new InvalidOperationException("旅行人员位置与路线进度不一致：" + actorId);
            }
        }
    }
}

public enum PersonSex { Unknown, Male, Female }
public enum LifeStage { Child, Adult, Elder, Deceased }
public enum EmploymentStatus { Unemployed, Employed, SelfEmployed, Retired }
public enum FamilyUnionStatus { Active, Dissolved }
public enum MedicalTreatmentStatus { Pending, Completed, Failed }

/// <summary>Canonical individual life-history record. Age is derived from the world calendar.</summary>
public sealed record PersonLifeProfile(
    string PersonId,
    PersonSex Sex = PersonSex.Unknown,
    int BirthDay = 1,
    string? FatherId = null,
    string? MotherId = null,
    string? SpouseId = null,
    int? DeathDay = null,
    string? DeathCause = null,
    EmploymentStatus Employment = EmploymentStatus.Unemployed,
    int EducationLevel = 0,
    int Health = 100,
    int Fertility = 50,
    int LastAgedDay = 0, LifeStage Stage = LifeStage.Adult);

public sealed record FamilyUnion(
    string Id, string FirstPersonId, string SecondPersonId,
    string HouseholdId, int StartDay, int? EndDay = null,
    FamilyUnionStatus Status = FamilyUnionStatus.Active);

public sealed record InheritanceRecord(
    string Id, string DeceasedPersonId, string HeirPersonId,
    string? SourceAccountId, string? HeirAccountId, long Amount, int Day,
    bool LiabilityTransferred = false);

public sealed record InheritedInventoryRecord(
    string Id, string InheritanceId, string CommodityId, long Quantity,
    string SourceAccountId, string HeirAccountId, int Day);

public sealed record EmploymentContract(
    string Id, string PersonId, string RegionId, string EmployerAccountId,
    long DailyWage, SocietySkill PrimarySkill, int StartDay,
    int? EndDay = null, bool Active = true);

public sealed record RegionalLaborMarket(
    string RegionId, int LaborSupply, int Employed, int Vacancies,
    int Unemployment, long AverageDailyWage, int HousingDemand,
    int MigrationPressure, int UpdatedDay,
    int FarmerVacancies = 0, int MerchantVacancies = 0,
    int CarrierVacancies = 0, int OfficialVacancies = 0,
    int LaborDemand = 0);

public sealed record MedicalTreatment(
    string Id, string HouseholdId, string RegionId, string MedicineId,
    int Quantity, int DiseaseRelief, int SanitationRelief, int ScheduledDay,
    MedicalTreatmentStatus Status = MedicalTreatmentStatus.Pending);

public sealed record MigrationRecord(
    string Id, string HouseholdId, string OriginRegionId, string DestinationRegionId,
    int Day, int Population, int RouteDanger, int HousingPressure);

public sealed record DomainWorldIntent(
    string Id, DomainWorldIntentType Type, string RegionId,
    string RequesterId = "player", IReadOnlyList<string>? ActorIds = null,
    string? ProjectId = null, string? BuildingId = null, string? ParcelId = null,
    BuildingType? BuildingType = null, string? TargetOwnerId = null,
    LandUse? LandUse = null, bool Delegated = false, string? ContractorId = null,
    bool Authorized = false, int Amount = 1, string? PersonId = null,
    IReadOnlyDictionary<SocietySkill, int>? SkillAllocation = null,
    SocietyTask? SocietyTask = null);

public sealed record WorldTransactionResult(IntegratedWorldState State, IReadOnlyList<string> Summaries);

/// <summary>
/// First direct C# port of the original Dart WorldTransactionEngine command layer.
/// State is copied into private mutable working collections; the input snapshot is never mutated.
/// Daily society/economy settlement and delegated contract payment are intentionally kept out of
/// this first slice and will be ported as their own deterministic subsystems.
/// </summary>
public sealed class WorldTransactionEngine
{
    public WorldTransactionResult Execute(
        IntegratedWorldState initial,
        string transactionId,
        IReadOnlyList<DomainWorldIntent> intents,
        bool advanceDay = true)
    {
        if (initial is null) throw new ArgumentNullException(nameof(initial));
        if (string.IsNullOrWhiteSpace(transactionId))
            throw new ArgumentException("世界事务编号不能为空", nameof(transactionId));

        Validate(initial);
        if (advanceDay)
            throw new NotSupportedException("世界日结算尚未完成 C# 迁移；请使用 advanceDay=false，避免静默跳过原有每日模拟。");
        if (intents.Select(x => x.Id).Distinct(StringComparer.Ordinal).Count() != intents.Count)
            throw new InvalidOperationException("事务内意图编号重复");

        var people = initial.Society.People.ToList();
        var households = initial.Society.Households.ToList();
        var regions = initial.Society.Regions.ToList();
        var tasks = initial.Society.Tasks.ToList();
        var land = initial.LandItems.ToList();
        var buildings = initial.BuildingItems.ToList();
        var projects = initial.ProjectItems.ToList();
        var stocks = initial.StockItems.ToList();
        var contractors = initial.ContractorItems.ToList();
        var events = initial.EventItems.ToList();
        var summaries = new List<string>();
        var day = initial.Society.Day;

        Region RegionById(string id) => regions.FirstOrDefault(x => x.Id == id)
            ?? throw new InvalidOperationException($"地区不存在：{id}");
        LandParcel ParcelById(string id) => land.FirstOrDefault(x => x.Id == id)
            ?? throw new InvalidOperationException($"地块不存在：{id}");
        void ReplaceParcel(LandParcel value) => land[land.FindIndex(x => x.Id == value.Id)] = value;
        void AddEvent(DomainWorldIntent intent, string type, string summary, string? subject = null)
        {
            events.Add(new WorldEventRecord(
                $"{transactionId}:{intent.Id}:{type}:{events.Count}", day, type, summary,
                subject ?? intent.ProjectId ?? intent.BuildingId ?? intent.ParcelId ?? intent.PersonId));
            summaries.Add(summary);
        }

        foreach (var intent in intents)
        {
            var region = RegionById(intent.RegionId);
            var actorIds = intent.ActorIds ?? [];
            if (actorIds.Distinct(StringComparer.Ordinal).Count() != actorIds.Count)
                throw new InvalidOperationException("同一人员不能在一项意图中重复计数");
            var crew = actorIds.Select(id => people.FirstOrDefault(p => p.Id == id)
                ?? throw new InvalidOperationException($"人物不存在：{id}")).ToList();
            if (crew.Any(p => p.RegionId != intent.RegionId))
                throw new InvalidOperationException("施工、验收或土地操作人员必须位于目标地区");
            var skills = EnumCompatibility.GetValues<SocietySkill>().ToDictionary(
                skill => skill, skill => crew.Sum(person => person.SkillRank(skill)));

            switch (intent.Type)
            {
                case DomainWorldIntentType.ScheduleSocietyTask:
                {
                    var task = intent.SocietyTask ?? throw new InvalidOperationException("任务意图缺少有效任务");
                    if (task.RegionId != intent.RegionId || task.ActorIds.Count == 0 ||
                        !task.ActorIds.OrderBy(value => value, StringComparer.Ordinal).SequenceEqual(actorIds.OrderBy(value => value, StringComparer.Ordinal)))
                        throw new InvalidOperationException("任务意图缺少有效任务、地区或人员");
                    if (tasks.Any(x => x.Id == task.Id) || initial.Society.CompletedTaskIds.Contains(task.Id))
                        throw new InvalidOperationException($"任务编号已存在或已完成：{task.Id}");
                    foreach (var actorId in task.ActorIds)
                    {
                        var person = people.FirstOrDefault(x => x.Id == actorId);
                        if (person is null || !person.Active || person.RegionId != task.RegionId ||
                            person.Energy <= 0 || (task.Action == SocietyAction.TrainSkill && person.Energy < 2))
                            throw new InvalidOperationException($"任务人员不在岗或不属于任务地区：{actorId}");
                    }
                    var dependencies = task.DependsOn ?? [];
                    if (dependencies.Any(id => !tasks.Any(x => x.Id == id) &&
                                               !initial.Society.CompletedTaskIds.Contains(id)))
                        throw new InvalidOperationException($"任务存在未登记的前置依赖：{task.Id}");
                    if (task.Action == SocietyAction.TransferLand)
                        throw new InvalidOperationException("土地权属必须通过地块事务转让，不能直接修改家庭耕地数字");
                    if (task.Action is SocietyAction.Transport or SocietyAction.Migrate)
                    {
                        if (string.IsNullOrWhiteSpace(task.TargetRegionId) || task.TargetRegionId == task.RegionId)
                            throw new InvalidOperationException("跨地区任务必须指定不同的目标地区");
                        RegionById(task.TargetRegionId);
                        var map = initial.Map ?? throw new InvalidOperationException("世界地图尚未配置，不能创建跨地区任务");
                        var quote = map.ShortestRoute(task.RegionId, task.TargetRegionId)
                            ?? throw new InvalidOperationException($"地区之间没有可通行路线：{task.RegionId} → {task.TargetRegionId}");
                        var protectedStops = quote.RegionIds.Skip(1).SkipLast(1).Count(regionId =>
                            buildings.Any(building => building.RegionId == regionId &&
                                building.Type is BuildingType.Fortress or BuildingType.Castle && building.Condition > 0));
                        task = task with
                        {
                            RouteCost = quote.TravelCost,
                            RouteToll = quote.Toll,
                            RouteDanger = Math.Max(0, quote.Danger - protectedStops * 8),
                            TravelDays = Math.Max(1, (quote.TravelCost + 1) / 2)
                        };
                    }
                    tasks.Add(task);
                    AddEvent(intent, "task_scheduled", $"任务 {task.Id} 已进入统一世界任务队列", task.Id);
                    break;
                }
                case DomainWorldIntentType.AllocatePersonSkills:
                {
                    if (intent.PersonId is null || intent.SkillAllocation is null ||
                        actorIds.Count != 1 || actorIds[0] != intent.PersonId)
                        throw new InvalidOperationException("技能配置意图缺少唯一人物或技能分配");
                    var index = people.FindIndex(x => x.Id == intent.PersonId);
                    if (index < 0) throw new InvalidOperationException($"技能配置人物不存在：{intent.PersonId}");
                    people[index] = people[index].AllocateSkills(intent.SkillAllocation);
                    AddEvent(intent, "person_skills_allocated", $"{people[index].Name} 的专项技能配置已更新");
                    break;
                }
                case DomainWorldIntentType.TransferLand:
                {
                    if (intent.ParcelId is null || string.IsNullOrWhiteSpace(intent.TargetOwnerId))
                        throw new InvalidOperationException("土地转让缺少地块或受让人");
                    var parcel = ParcelById(intent.ParcelId);
                    if (parcel.RegionId != intent.RegionId)
                        throw new InvalidOperationException("地块不属于当前转让地区");
                    if (!households.Any(x => x.Id == intent.TargetOwnerId && x.RegionId == parcel.RegionId))
                        throw new InvalidOperationException("土地受让人必须是同一地区的已登记家庭");
                    if (parcel.OwnerId != intent.RequesterId || parcel.Title != LandTitle.Private)
                        throw new InvalidOperationException("只有登记权利人可以转让私人土地");
                    if (parcel.ReservedByProjectId is not null)
                        throw new InvalidOperationException("建设中的土地不能转让");
                    ReplaceParcel(parcel with { OwnerId = intent.TargetOwnerId });
                    AddEvent(intent, "land_transferred", $"地块 {parcel.Id} 已转让给 {intent.TargetOwnerId}");
                    break;
                }
                case DomainWorldIntentType.ChangeLandUse:
                {
                    if (intent.ParcelId is null || intent.LandUse is null)
                        throw new InvalidOperationException("土地用途变更参数不足");
                    var parcel = ParcelById(intent.ParcelId);
                    if (parcel.RegionId != intent.RegionId)
                        throw new InvalidOperationException("地块不属于当前用途变更地区");
                    var authorized = parcel.OwnerId == intent.RequesterId ||
                        (parcel.Title != LandTitle.Private && intent.Authorized);
                    if (!authorized) throw new InvalidOperationException("土地用途变更缺少权属或审批");
                    if (parcel.ReservedByProjectId is not null)
                        throw new InvalidOperationException("建设占用地块不能变更用途");
                    if (intent.LandUse == LandUse.Farmland && parcel.Quality < 20)
                        throw new InvalidOperationException("地力低于20，不能直接登记为耕地");
                    ReplaceParcel(parcel with { Use = intent.LandUse.Value });
                    AddEvent(intent, "land_use_changed", $"地块 {parcel.Id} 用途变更为 {intent.LandUse}");
                    break;
                }
                case DomainWorldIntentType.ManageEconomy:
                    throw new NotSupportedException("经济意图将在 WorldEconomyEngine 的 C# 迁移提交中接入；当前不允许静默忽略");
                case DomainWorldIntentType.StartConstruction:
                case DomainWorldIntentType.AdvanceConstruction:
                case DomainWorldIntentType.CommissionConstruction:
                case DomainWorldIntentType.RectifyConstruction:
                case DomainWorldIntentType.RepairBuilding:
                case DomainWorldIntentType.UpgradeBuilding:
                    throw new NotSupportedException($"建设意图 {intent.Type} 的 C# 施工规则尚未迁移，拒绝部分执行");
                default:
                    throw new ArgumentOutOfRangeException(nameof(intent.Type));
            }
        }

        var state = new IntegratedWorldState(
            initial.Society with { People = people.AsReadOnly(), Regions = regions.AsReadOnly(), Tasks = tasks.AsReadOnly() },
            land.AsReadOnly(), buildings.AsReadOnly(), projects.AsReadOnly(), stocks.AsReadOnly(),
            initial.HealthItems, contractors.AsReadOnly(), events.AsReadOnly(), initial.SchemaVersion, initial.Map, initial.Environment,
            initial.EconomicAccountItems, initial.EconomicLedgerItems, initial.EconomicInventoryItems,
            initial.MarketOrderItems, initial.LandLeaseItems, initial.EconomicDebtItems,
            initial.CultivationProfileItems, initial.TaskAssignmentItems,
            initial.PersonProfileItems, initial.FamilyUnionItems, initial.InheritanceRecordItems,
            initial.EmploymentContractItems, initial.LaborMarketItems, initial.MedicalTreatmentItems,
            initial.MigrationRecordItems, initial.InheritedInventoryItems, initial.WorldTravelItems);
        state = SyncLand(state);
        Validate(state);
        return new WorldTransactionResult(state, summaries.AsReadOnly());
    }

    internal static IntegratedWorldState SyncLand(IntegratedWorldState state)
    {
        if (state.LandItems.Count == 0) return state;
        var households = state.Society.Households.Select(home =>
        {
            var owned = state.LandItems.Where(x => x.OwnerId == home.Id && x.RegionId == home.RegionId).ToList();
            if (owned.Count == 0)
                return home with { Farmland = 0, CultivatedArea = 0, HasLandRight = false, LandQuality = 50 };
            var farms = owned.Where(x => x.Use == LandUse.Farmland).ToList();
            var area = farms.Sum(x => x.Area);
            var quality = area == 0 ? 50 : farms.Sum(x => x.Area * Math.Clamp(x.Quality + x.Irrigation / 4, 0, 100)) / area;
            return home with { Farmland = area, CultivatedArea = area, LandQuality = quality, HasLandRight = true };
        }).ToList();
        return state with { Society = state.Society with { Households = households.AsReadOnly() } };
    }

    internal static void Validate(IntegratedWorldState state)
    {
        var regions = state.Society.Regions.Select(x => x.Id).ToHashSet(StringComparer.Ordinal);
        if (state.Map is not null)
            state.Map.Validate(state.Society.Regions);
        if (state.Society.Day < 1 || state.Society.Version < 1 || state.Society.TaxCost < 1)
            throw new InvalidOperationException("社会日期、版本或税务执行成本无效");
        foreach (var region in state.Society.Regions)
            if (string.IsNullOrWhiteSpace(region.Id) || string.IsNullOrWhiteSpace(region.Name) ||
                region.Warehouse < 0 || region.Capacity < 0 || region.Warehouse > region.Capacity ||
                region.Market < 0 || region.FieldGrain < 0 || region.BasePrice < 1 || region.Price < 1 ||
                region.TransportCost < 1 || region.Treasury < 0 || region.Order is < 0 or > 100 ||
                region.StorageProtection is < 0 or > 100 ||
                region.HousingDemand < 0 || region.HousingPrice < 0 || region.WageIndex < 0 ||
                region.LaborSupply < 0 || region.LaborDemand < 0 ||
                region.MigrationInflow < 0 || region.MigrationOutflow < 0 ||
                region.LandDemand < 0 || region.LandPriceIndex < 0)
                throw new InvalidOperationException($"地区库存、价格、财政或环境参数无效：{region.Id}");
        var ids = new HashSet<string>(StringComparer.Ordinal);
        foreach (var person in state.Society.People)
            if (string.IsNullOrWhiteSpace(person.Id) || !ids.Add(person.Id))
                throw new InvalidOperationException($"人物编号为空或重复：{person.Id}");
        ids.Clear();
        foreach (var home in state.Society.Households)
            if (string.IsNullOrWhiteSpace(home.Id) || !ids.Add(home.Id) ||
                !regions.Contains(home.RegionId) || home.Population < 0 || home.Grain < 0 ||
                home.Farmland < 0 || home.CultivatedArea < 0 || home.TaxRate is < 0 or > 100 ||
                home.AgeYears < 0 || home.LastHarvestDay < 0 || home.LastTaxDay < 0 ||
                home.ParentHouseholdId == home.Id ||
                home.ParentHouseholdId is not null &&
                    !state.Society.Households.Any(parent => parent.Id == home.ParentHouseholdId) ||
                home.LandQuality is < 0 or > 100 ||
                home.ChildCount < 0 || home.AdultCount < 0 || home.ElderCount < 0 ||
                (long)home.ChildCount + home.AdultCount + home.ElderCount > home.Population)
                throw new InvalidOperationException($"家庭编号、人口结构或地区无效：{home.Id}");
        foreach (var person in state.Society.People)
            if (person.Energy is < 0 or > 100 || person.Experience < 0 ||
                person.Level < 1 || person.Workload < 0 || person.Skill is < 0 or > 100 ||
                person.Skills?.Any(skill => !EnumCompatibility.IsDefined(skill.Key) || skill.Value is < 0 or > 100) == true ||
                person.HouseholdId is not null &&
                    !state.Society.Households.Any(home => home.Id == person.HouseholdId) ||
                person.EconomicAccountId is not null &&
                    !state.EconomicAccountItems.Any(account => account.Id == person.EconomicAccountId))
                throw new InvalidOperationException($"人物属性、家庭或经济账户引用无效：{person.Id}");
        foreach (var home in state.Society.Households)
            if (home.EconomicAccountId is not null &&
                !state.EconomicAccountItems.Any(account => account.Id == home.EconomicAccountId))
                throw new InvalidOperationException($"家庭经济账户引用无效：{home.Id}");
        ids.Clear();
        foreach (var profile in state.PersonProfileItems)
            if (string.IsNullOrWhiteSpace(profile.PersonId) || !ids.Add(profile.PersonId) ||
                !state.Society.People.Any(person => person.Id == profile.PersonId) ||
                !EnumCompatibility.IsDefined(profile.Sex) || profile.BirthDay > state.Society.Day + 1 ||
                profile.DeathDay is not null && (profile.DeathDay < profile.BirthDay ||
                    profile.DeathDay > state.Society.Day + 1) ||
                profile.DeathDay is null && profile.DeathCause is not null ||
                profile.DeathDay is not null &&
                    state.Society.People.Any(person => person.Id == profile.PersonId && person.Active) ||
                profile.EducationLevel is < 0 or > 10 || profile.Health is < 0 or > 100 ||
                profile.Fertility is < 0 or > 100 || profile.LastAgedDay < 0 ||
                profile.LastAgedDay > state.Society.Day + 1 ||
                profile.FatherId == profile.PersonId || profile.MotherId == profile.PersonId ||
                profile.FatherId is not null && !state.Society.People.Any(person => person.Id == profile.FatherId) ||
                profile.MotherId is not null && !state.Society.People.Any(person => person.Id == profile.MotherId) ||
                profile.SpouseId is not null && !state.Society.People.Any(person => person.Id == profile.SpouseId) ||
                !EnumCompatibility.IsDefined(profile.Employment) || !EnumCompatibility.IsDefined(profile.Stage))
                throw new InvalidOperationException($"人物生命档案无效：{profile.PersonId}");
        ids.Clear();
        foreach (var union in state.FamilyUnionItems)
            if (string.IsNullOrWhiteSpace(union.Id) || !ids.Add(union.Id) ||
                union.FirstPersonId == union.SecondPersonId ||
                !state.PersonProfileItems.Any(profile => profile.PersonId == union.FirstPersonId) ||
                !state.PersonProfileItems.Any(profile => profile.PersonId == union.SecondPersonId) ||
                !state.Society.Households.Any(home => home.Id == union.HouseholdId) ||
                union.StartDay < 1 || union.StartDay > state.Society.Day + 1 ||
                union.EndDay is not null && (union.EndDay < union.StartDay || union.EndDay > state.Society.Day + 1) ||
                !EnumCompatibility.IsDefined(union.Status) ||
                union.Status == FamilyUnionStatus.Active && union.EndDay is not null)
                throw new InvalidOperationException($"家庭婚姻关系无效：{union.Id}");
        ids.Clear();
        foreach (var contract in state.EmploymentContractItems)
            if (string.IsNullOrWhiteSpace(contract.Id) || !ids.Add(contract.Id) ||
                !state.Society.People.Any(person => person.Id == contract.PersonId) ||
                !regions.Contains(contract.RegionId) || contract.DailyWage < 0 ||
                contract.StartDay < 1 || contract.StartDay > state.Society.Day + 1 ||
                contract.EndDay is not null && contract.EndDay < contract.StartDay ||
                !EnumCompatibility.IsDefined(contract.PrimarySkill) ||
                !state.EconomicAccountItems.Any(account => account.Id == contract.EmployerAccountId) ||
                state.Society.People.FirstOrDefault(person => person.Id == contract.PersonId)?.EconomicAccountId is null ||
                !state.EconomicAccountItems.Any(account =>
                    account.Id == state.Society.People.First(person => person.Id == contract.PersonId).EconomicAccountId))
                throw new InvalidOperationException($"劳动合同无效：{contract.Id}");
        if (state.EmploymentContractItems.Where(contract => contract.Active)
            .GroupBy(contract => contract.PersonId, StringComparer.Ordinal).Any(group => group.Count() > 1))
            throw new InvalidOperationException("同一人物不能同时持有多份有效劳动合同");
        ids.Clear();
        foreach (var market in state.LaborMarketItems)
            if (string.IsNullOrWhiteSpace(market.RegionId) || !ids.Add(market.RegionId) ||
                !regions.Contains(market.RegionId) || market.LaborSupply < 0 ||
                market.Employed < 0 || market.Employed > market.LaborSupply ||
                market.Vacancies < 0 || market.Unemployment != market.LaborSupply - market.Employed ||
                market.AverageDailyWage < 0 || market.HousingDemand < 0 ||
                market.MigrationPressure is < -100 or > 100 ||
                market.UpdatedDay < 1 || market.UpdatedDay > state.Society.Day + 1 ||
                market.FarmerVacancies < 0 || market.MerchantVacancies < 0 ||
                market.CarrierVacancies < 0 || market.OfficialVacancies < 0 ||
                market.LaborDemand < 0 ||
                market.Vacancies != market.FarmerVacancies + market.MerchantVacancies +
                    market.CarrierVacancies + market.OfficialVacancies)
                throw new InvalidOperationException($"地区劳动力市场数据无效：{market.RegionId}");
        ids.Clear();
        foreach (var treatment in state.MedicalTreatmentItems)
            if (string.IsNullOrWhiteSpace(treatment.Id) || !ids.Add(treatment.Id) ||
                !state.Society.Households.Any(home => home.Id == treatment.HouseholdId) ||
                !regions.Contains(treatment.RegionId) || string.IsNullOrWhiteSpace(treatment.MedicineId) ||
                treatment.Quantity <= 0 || treatment.DiseaseRelief < 0 ||
                treatment.SanitationRelief < 0 || treatment.ScheduledDay < 1 ||
                !EnumCompatibility.IsDefined(treatment.Status))
                throw new InvalidOperationException($"医疗治疗计划无效：{treatment.Id}");
        ids.Clear();
        foreach (var migration in state.MigrationRecordItems)
            if (string.IsNullOrWhiteSpace(migration.Id) || !ids.Add(migration.Id) ||
                !state.Society.Households.Any(home => home.Id == migration.HouseholdId) ||
                !regions.Contains(migration.OriginRegionId) || !regions.Contains(migration.DestinationRegionId) ||
                migration.OriginRegionId == migration.DestinationRegionId ||
                migration.Day < 1 || migration.Day > state.Society.Day + 1 ||
                migration.Population < 0 || migration.RouteDanger is < 0 or > 100 ||
                migration.HousingPressure < 0)
                throw new InvalidOperationException($"人口迁徙记录无效：{migration.Id}");
        ids.Clear();
        foreach (var inheritance in state.InheritanceRecordItems)
            if (string.IsNullOrWhiteSpace(inheritance.Id) || !ids.Add(inheritance.Id) ||
                !state.Society.People.Any(person => person.Id == inheritance.DeceasedPersonId) ||
                !state.Society.People.Any(person => person.Id == inheritance.HeirPersonId) ||
                inheritance.DeceasedPersonId == inheritance.HeirPersonId ||
                inheritance.Amount < 0 || inheritance.Day < 1 || inheritance.Day > state.Society.Day + 1 ||
                inheritance.Amount > 0 && (inheritance.SourceAccountId is null || inheritance.HeirAccountId is null ||
                    !state.EconomicAccountItems.Any(account => account.Id == inheritance.SourceAccountId) ||
                    !state.EconomicAccountItems.Any(account => account.Id == inheritance.HeirAccountId)))
                throw new InvalidOperationException($"继承记录无效：{inheritance.Id}");
        ids.Clear();
        foreach (var inherited in state.InheritedInventoryItems)
            if (string.IsNullOrWhiteSpace(inherited.Id) || !ids.Add(inherited.Id) ||
                string.IsNullOrWhiteSpace(inherited.InheritanceId) ||
                !state.InheritanceRecordItems.Any(record => record.Id == inherited.InheritanceId) ||
                string.IsNullOrWhiteSpace(inherited.CommodityId) || inherited.Quantity <= 0 ||
                !state.EconomicAccountItems.Any(account => account.Id == inherited.SourceAccountId) ||
                !state.EconomicAccountItems.Any(account => account.Id == inherited.HeirAccountId) ||
                inherited.SourceAccountId == inherited.HeirAccountId ||
                inherited.Day < 1 || inherited.Day > state.Society.Day + 1)
                throw new InvalidOperationException($"继承库存记录无效：{inherited.Id}");
        ids.Clear();
        foreach (var health in state.HealthItems)
            if (string.IsNullOrWhiteSpace(health.HouseholdId) || !ids.Add(health.HouseholdId) ||
                !state.Society.Households.Any(home => home.Id == health.HouseholdId) ||
                health.DiseaseBurden is < 0 or > 100 || health.Sanitation is < 0 or > 100 ||
                health.Nutrition is < 0 or > 100 || health.LastOutbreakDay < 0 ||
                health.LastOutbreakDay > state.Society.Day + 1 ||
                health.LastUpdatedDay < 0 || health.LastUpdatedDay > state.Society.Day + 1)
                throw new InvalidOperationException($"家庭健康档案无效：{health.HouseholdId}");
        ids.Clear();
        foreach (var parcel in state.LandItems)
            if (string.IsNullOrWhiteSpace(parcel.Id) || !ids.Add(parcel.Id) ||
                !regions.Contains(parcel.RegionId) || string.IsNullOrWhiteSpace(parcel.OwnerId) ||
                parcel.Area <= 0 || parcel.Quality is < 0 or > 100 || parcel.Irrigation is < 0 or > 100 ||
                parcel.MarketValue < 0)
                throw new InvalidOperationException($"地块编号、权属、面积、地力或灌溉参数无效：{parcel.Id}");
        ids.Clear();
        foreach (var building in state.BuildingItems)
            if (string.IsNullOrWhiteSpace(building.Id) || !ids.Add(building.Id) ||
                !regions.Contains(building.RegionId) || building.Level < 1 || building.Condition is < 0 or > 100)
                throw new InvalidOperationException($"建筑数据无效：{building.Id}");
        ids.Clear();
        foreach (var project in state.ProjectItems)
            if (string.IsNullOrWhiteSpace(project.Id) || !ids.Add(project.Id) ||
                !regions.Contains(project.RegionId) || project.Progress is < 0 or > 100 ||
                project.ContractPaid < 0 || project.ContractPaid > project.ContractTotal)
                throw new InvalidOperationException($"建设项目数据无效：{project.Id}");
        var activeWorkerAssignments = new HashSet<string>(StringComparer.Ordinal);
        foreach (var project in state.ProjectItems)
        {
            if (project.LandParcelId is not null &&
                !state.LandItems.Any(parcel => parcel.Id == project.LandParcelId &&
                    parcel.RegionId == project.RegionId))
                throw new InvalidOperationException($"建设项目引用的地块不存在：{project.Id}");
            if (project.Delegated &&
                (string.IsNullOrWhiteSpace(project.ContractorId) ||
                 !state.ContractorItems.Any(contractor => contractor.Id == project.ContractorId)))
                throw new InvalidOperationException($"委托项目缺少有效承包方：{project.Id}");
            foreach (var workerId in project.WorkerIds ?? [])
                if (!state.Society.People.Any(person => person.Id == workerId && person.RegionId == project.RegionId))
                    throw new InvalidOperationException($"建设项目施工人员引用无效：{project.Id}/{workerId}");
            if (project.ContractTotal < 0 || project.ContractStartDay < 0 ||
                project.ContractDueDay < 0 || project.PenaltyAmount < 0 ||
                project.QualityScore is < 0 or > 100 || project.RectificationAttempts < 0)
                throw new InvalidOperationException($"建设合同或质量参数无效：{project.Id}");
            if (!project.Defaulted && project.Progress < 100)
                foreach (var workerId in project.WorkerIds ?? [])
                    if (!activeWorkerAssignments.Add(workerId))
                        throw new InvalidOperationException($"施工人员同时被多个项目占用：{workerId}");
        }
        foreach (var parcel in state.LandItems.Where(parcel => parcel.ReservedByProjectId is not null))
            if (!state.ProjectItems.Any(project => project.Id == parcel.ReservedByProjectId))
                throw new InvalidOperationException($"地块占用引用无效：{parcel.Id}");
        foreach (var stock in state.StockItems)
            if (!regions.Contains(stock.RegionId) || stock.Items.Values.Any(x => x < 0))
                throw new InvalidOperationException($"材料库存数据无效：{stock.RegionId}");
        ids.Clear();
        foreach (var contractor in state.ContractorItems)
            if (string.IsNullOrWhiteSpace(contractor.Id) || !ids.Add(contractor.Id) ||
                !regions.Contains(contractor.RegionId) || contractor.AvailableLabor < 0 ||
                contractor.Reputation is < 0 or > 100 ||
                contractor.Skills.Values.Any(skill => skill < 0 || skill > 100) ||
                contractor.AccountId is not null &&
                    !state.EconomicAccountItems.Any(account => account.Id == contractor.AccountId))
                throw new InvalidOperationException($"承包方数据无效：{contractor.Id}");
        ids.Clear();
        foreach (var task in state.Society.Tasks)
            if (string.IsNullOrWhiteSpace(task.Id) || !ids.Add(task.Id) ||
                !EnumCompatibility.IsDefined(task.Action) || !regions.Contains(task.RegionId) || task.Amount <= 0 ||
                task.ActorIds.Count == 0 ||
                task.ActorIds.Distinct(StringComparer.Ordinal).Count() != task.ActorIds.Count ||
                task.ActorIds.Any(actorId => !state.Society.People.Any(person => person.Id == actorId)) ||
                task.HouseholdId is not null &&
                    !state.Society.Households.Any(home => home.Id == task.HouseholdId) ||
                task.DependsOn?.Distinct(StringComparer.Ordinal).Count() != task.DependsOn?.Count ||
                task.DependsOn?.Contains(task.Id, StringComparer.Ordinal) == true ||
                task.RouteCost < 0 || task.RouteToll < 0 || task.RouteDanger is < 0 or > 100 ||
                task.TravelDays < 0 || task.UnitPrice < 0 ||
                task.TargetRegionId is not null && !regions.Contains(task.TargetRegionId) ||
                task.ParcelId is not null && !state.LandItems.Any(parcel => parcel.Id == task.ParcelId) ||
                task.TargetOwnerId is not null && !state.Society.Households.Any(home => home.Id == task.TargetOwnerId) ||
                task.NewHouseholdId is not null &&
                    (string.IsNullOrWhiteSpace(task.NewHouseholdId) ||
                     !state.Society.CompletedTaskIds.Contains(task.Id, StringComparer.Ordinal) &&
                     state.Society.Households.Any(home => home.Id == task.NewHouseholdId)) ||
                task.Action is SocietyAction.Harvest or SocietyAction.Store or
                    SocietyAction.AssessTax or SocietyAction.Relief or SocietyAction.SplitHousehold &&
                    task.HouseholdId is null ||
                task.Action is SocietyAction.Migrate or SocietyAction.Transport &&
                    (task.TargetRegionId is null || task.TargetRegionId == task.RegionId) ||
                task.Action == SocietyAction.TransferLand &&
                    (task.HouseholdId is null || task.ParcelId is null || task.TargetOwnerId is null) ||
                task.Action == SocietyAction.TrainSkill &&
                    (task.TrainingSkill is null || task.ActorIds.Count < 2) ||
                task.Action == SocietyAction.Trade &&
                    (string.IsNullOrWhiteSpace(task.CommodityId) ||
                     string.IsNullOrWhiteSpace(task.BuyerAccountId) ||
                     string.IsNullOrWhiteSpace(task.SellerAccountId) || task.UnitPrice <= 0 ||
                     !state.EconomicAccountItems.Any(account => account.Id == task.BuyerAccountId) ||
                     !state.EconomicAccountItems.Any(account => account.Id == task.SellerAccountId) ||
                     task.BuyerAccountId == task.SellerAccountId) ||
                task.Action == SocietyAction.AssessTax &&
                    (task.HouseholdId is null ||
                     state.Society.Households.FirstOrDefault(home => home.Id == task.HouseholdId)?.EconomicAccountId is null ||
                     !state.Society.Regions.Any(region => region.Id == task.RegionId && region.TreasuryAccountId is not null)) ||
                task.Action == SocietyAction.Relief &&
                    (task.HouseholdId is null ||
                     state.Society.Households.FirstOrDefault(home => home.Id == task.HouseholdId)?.EconomicAccountId is null ||
                     !state.Society.Regions.Any(region => region.Id == task.RegionId && region.TreasuryAccountId is not null)))
                throw new InvalidOperationException($"社会任务数据无效：{task.Id}");
        if (state.Society.CompletedTaskIds.Distinct(StringComparer.Ordinal).Count() !=
            state.Society.CompletedTaskIds.Count)
            throw new InvalidOperationException("已完成任务编号重复");
        foreach (var task in state.Society.Tasks)
            foreach (var dependency in task.DependsOn ?? [])
                if (!state.Society.CompletedTaskIds.Contains(dependency, StringComparer.Ordinal) &&
                    !state.Society.Tasks.Any(candidate => candidate.Id == dependency))
                    throw new InvalidOperationException($"任务依赖不存在：{task.Id}/{dependency}");
        ids.Clear();
        foreach (var item in state.EventItems)
            if (string.IsNullOrWhiteSpace(item.Id) || !ids.Add(item.Id) ||
                string.IsNullOrWhiteSpace(item.Type) || item.Day < 1 || item.Day > state.Society.Day + 1)
                throw new InvalidOperationException($"世界事件数据无效：{item.Id}");
        if (state.Environment is not null &&
            (!EnumCompatibility.IsDefined(state.Environment.Season) || !EnumCompatibility.IsDefined(state.Environment.Weather) ||
             state.Environment.Day < 1 || state.Environment.Day < state.Society.Day ||
             state.Environment.Day > state.Society.Day + 1))
            throw new InvalidOperationException("世界环境日期或天气枚举无效");
        foreach (var region in state.Society.Regions)
        {
            if ((region.TreasuryAccountId is null) != (region.FiscalExpenseAccountId is null))
                throw new InvalidOperationException($"地区财政账户必须成对配置：{region.Id}");
            if (region.TreasuryAccountId is not null)
            {
                var treasury = state.EconomicAccountItems.FirstOrDefault(x => x.Id == region.TreasuryAccountId);
                var expense = state.EconomicAccountItems.FirstOrDefault(x => x.Id == region.FiscalExpenseAccountId);
                if (treasury is null || expense is null || treasury.Id == expense.Id ||
                    treasury.Kind != EconomicAccountKind.Government ||
                    !StringComparer.Ordinal.Equals(treasury.CurrencyCode, expense.CurrencyCode))
                    throw new InvalidOperationException($"地区财政账户无效：{region.Id}");
            }
        }
        ids.Clear();
        foreach (var account in state.EconomicAccountItems)
            if (string.IsNullOrWhiteSpace(account.Id) || !ids.Add(account.Id) ||
                string.IsNullOrWhiteSpace(account.OwnerId) || string.IsNullOrWhiteSpace(account.CurrencyCode) ||
                account.CreditLimit < 0 || account.Balance < -account.CreditLimit ||
                !EnumCompatibility.IsDefined(account.Kind))
                throw new InvalidOperationException($"经济账户数据无效：{account.Id}");
        ids.Clear();
        foreach (var entry in state.EconomicLedgerItems)
            if (string.IsNullOrWhiteSpace(entry.Id) || !ids.Add(entry.Id) ||
                entry.Day < 1 || entry.Day > state.Society.Day + 1 || entry.Amount <= 0 ||
                !state.EconomicAccountItems.Any(x => x.Id == entry.DebitAccountId) ||
                !state.EconomicAccountItems.Any(x => x.Id == entry.CreditAccountId) ||
                entry.DebitAccountId == entry.CreditAccountId ||
                !StringComparer.Ordinal.Equals(
                    state.EconomicAccountItems.Single(x => x.Id == entry.DebitAccountId).CurrencyCode,
                    state.EconomicAccountItems.Single(x => x.Id == entry.CreditAccountId).CurrencyCode) ||
                string.IsNullOrWhiteSpace(entry.EntryType) || string.IsNullOrWhiteSpace(entry.ReferenceId))
                throw new InvalidOperationException($"经济账目数据无效：{entry.Id}");
        var inventoryKeys = new HashSet<string>(StringComparer.Ordinal);
        foreach (var inventory in state.EconomicInventoryItems)
            if (!state.EconomicAccountItems.Any(x => x.Id == inventory.AccountId) ||
                string.IsNullOrWhiteSpace(inventory.CommodityId) || inventory.Quantity < 0 ||
                !inventoryKeys.Add(inventory.AccountId + "|" + inventory.CommodityId))
                throw new InvalidOperationException($"经济库存数据无效：{inventory.AccountId}/{inventory.CommodityId}");
        ids.Clear();
        foreach (var order in state.MarketOrderItems)
            if (string.IsNullOrWhiteSpace(order.Id) || !ids.Add(order.Id) ||
                !regions.Contains(order.RegionId) || !state.EconomicAccountItems.Any(x => x.Id == order.AccountId) ||
                string.IsNullOrWhiteSpace(order.CommodityId) || !EnumCompatibility.IsDefined(order.Side) ||
                order.Quantity < 0 || order.RemainingQuantity < 0 || order.RemainingQuantity > order.Quantity ||
                order.LimitPrice <= 0 || order.CreatedDay < 1 || order.CreatedDay > state.Society.Day + 1)
                throw new InvalidOperationException($"市场订单数据无效：{order.Id}");
        ids.Clear();
        foreach (var lease in state.LandLeaseItems)
            if (string.IsNullOrWhiteSpace(lease.Id) || !ids.Add(lease.Id) ||
                !state.LandItems.Any(x => x.Id == lease.ParcelId) ||
                !state.EconomicAccountItems.Any(x => x.Id == lease.LessorAccountId) ||
                !state.EconomicAccountItems.Any(x => x.Id == lease.LesseeAccountId) ||
                lease.LessorAccountId == lease.LesseeAccountId || lease.RentPerPeriod < 0 ||
                lease.PeriodDays < 1 || lease.NextDueDay < 1 || lease.Arrears < 0)
                throw new InvalidOperationException($"土地租赁合同数据无效：{lease.Id}");
        ids.Clear();
        foreach (var debt in state.EconomicDebtItems)
            if (string.IsNullOrWhiteSpace(debt.Id) || !ids.Add(debt.Id) ||
                !state.EconomicAccountItems.Any(x => x.Id == debt.BorrowerAccountId) ||
                !state.EconomicAccountItems.Any(x => x.Id == debt.LenderAccountId) ||
                debt.BorrowerAccountId == debt.LenderAccountId || debt.PrincipalOutstanding < 0 ||
                debt.AnnualInterestBasisPoints < 0 || debt.LastAccruedDay < 1 ||
                debt.DueDay < 1 || debt.AccruedInterest < 0 ||
                debt.InterestRemainder < 0)
                throw new InvalidOperationException($"经济债务数据无效：{debt.Id}");
        ids.Clear();
        foreach (var assignment in state.TaskAssignmentItems)
            if (string.IsNullOrWhiteSpace(assignment.TaskId) || !ids.Add(assignment.TaskId) ||
                (!state.Society.Tasks.Any(task => task.Id == assignment.TaskId) &&
                 !state.Society.CompletedTaskIds.Contains(assignment.TaskId, StringComparer.Ordinal)) ||
                state.Society.Tasks.FirstOrDefault(task => task.Id == assignment.TaskId) is { } assignedTask &&
                    !assignment.ActorIds.SequenceEqual(assignedTask.ActorIds, StringComparer.Ordinal) ||
                assignment.AssignedDay < 1 || assignment.AssignedDay > state.Society.Day + 1 ||
                assignment.ActorIds.Count == 0 ||
                assignment.ActorIds.Distinct(StringComparer.Ordinal).Count() != assignment.ActorIds.Count ||
                assignment.ActorIds.Any(actorId => !state.Society.People.Any(person => person.Id == actorId)) ||
                assignment.RemainingTravelDays < 0 || assignment.AttemptCount < 0 ||
                assignment.Status == TaskAssignmentStatus.InProgress && assignment.RemainingTravelDays == 0 ||
                assignment.Status == TaskAssignmentStatus.Completed &&
                    !state.Society.CompletedTaskIds.Contains(assignment.TaskId, StringComparer.Ordinal) ||
                assignment.Status is TaskAssignmentStatus.Assigned or TaskAssignmentStatus.InProgress or TaskAssignmentStatus.Deferred &&
                    state.Society.CompletedTaskIds.Contains(assignment.TaskId, StringComparer.Ordinal) ||
                !EnumCompatibility.IsDefined(assignment.Status))
                throw new InvalidOperationException($"任务分派记录无效：{assignment.TaskId}");
        var taskReservedWorkers = state.TaskAssignmentItems
            .Where(item => item.Status is TaskAssignmentStatus.Assigned or TaskAssignmentStatus.InProgress)
            .SelectMany(item => item.ActorIds)
            .ToHashSet(StringComparer.Ordinal);
        if (taskReservedWorkers.Overlaps(activeWorkerAssignments))
            throw new InvalidOperationException("同一人员不能同时执行社会任务和未完工建设项目");
        var assignedActorDays = new HashSet<string>(StringComparer.Ordinal);
        foreach (var assignment in state.TaskAssignmentItems.Where(item =>
            item.Status is TaskAssignmentStatus.Assigned or TaskAssignmentStatus.InProgress or TaskAssignmentStatus.Completed))
            foreach (var actorId in assignment.ActorIds)
                if (!assignedActorDays.Add(assignment.AssignedDay + "|" + actorId))
                    throw new InvalidOperationException($"同一人员同一天不能重复承接任务：{actorId}/{assignment.AssignedDay}");
        ids.Clear();
        foreach (var profile in state.CultivationProfileItems)
        {
            if (string.IsNullOrWhiteSpace(profile.PersonId) || !ids.Add(profile.PersonId) ||
                !state.Society.People.Any(person => person.Id == profile.PersonId) ||
                profile.Constitution is < 0 or > 100 || profile.Comprehension is < 0 or > 100 || profile.Experience < 0 ||
                profile.Energy is < 0 or > 100 || profile.SpiritStones < 0 ||
                !EnumCompatibility.IsDefined(profile.Realm) || profile.RealmProgress < 0 ||
                profile.RealmStage is < 0 or > 3 || profile.DailyExperience < 0 ||
                profile.LastPracticeDay < -1 || profile.InsightCount < 0)
                throw new InvalidOperationException($"修行档案数据无效：{profile.PersonId}");
            var techniques = (profile.Techniques ?? Array.Empty<CultivationTechnique>()).ToList();
            if (profile.Technique is not null &&
                !techniques.Any(technique => technique.Id == profile.Technique.Id))
                techniques.Add(profile.Technique);
            var techniqueIds = new HashSet<string>(StringComparer.Ordinal);
            foreach (var technique in techniques)
                if (string.IsNullOrWhiteSpace(technique.Id) || string.IsNullOrWhiteSpace(technique.Name) ||
                    !techniqueIds.Add(technique.Id) || technique.Tier is < 1 or > 9 ||
                    technique.Proficiency is < 0 or > 10_000 ||
                    technique.Compatibility is < 0 or > 100)
                    throw new InvalidOperationException($"功法数据无效：{profile.PersonId}/{technique.Id}");
        }
    }
}
