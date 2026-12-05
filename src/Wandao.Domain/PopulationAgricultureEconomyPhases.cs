namespace Wandao.Domain;

/// <summary>
/// Deterministic daily population and household-cohort settlement.
/// Reads only the supplied candidate snapshot and returns a new candidate.
/// </summary>
public sealed class PopulationDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "population";
    public int Order => 1;
    public IReadOnlyList<string> DependsOn => ["environment"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var migration = HouseholdPopulationIdentityMigration.Materialize(candidate, context.Day.Value, context.TickId);
        candidate = migration.State;
        var households = new List<Household>(candidate.Society.Households.Count);
        var healthUpdates = new Dictionary<string, HealthRecord>(StringComparer.Ordinal);
        var personUpdates = new Dictionary<string, Person>(StringComparer.Ordinal);
        var profileUpdates = new Dictionary<string, PersonLifeProfile>(StringComparer.Ordinal);
        var healthEvents = new List<WorldEvent>();
        var environment = WorldEnvironmentRules.ForDay(candidate.Society.WeatherSeed, context.Day.Value);
        foreach (var home in candidate.Society.Households.OrderBy(x => x.Id, StringComparer.Ordinal))
        {
            var eaten = Math.Min(home.Grain, home.Population);
            var shortage = home.Population - eaten;
            var priorHealth = candidate.HealthItems.FirstOrDefault(item => item.HouseholdId == home.Id)
                ?? new HealthRecord(home.Id);
            var population = home.Population;
            var deaths = 0;
            var famineDeaths = 0;
            var children = Math.Clamp(home.ChildCount, 0, population);
            var elders = Math.Clamp(home.ElderCount, 0, population - children);
            var adults = population - children - elders;
            var yearEnd = context.Day.Value % 360 == 0;
            if (yearEnd)
            {
                var matured = children > 0 ? (int)(((long)children + 19) / 20) : 0;
                var becameElder = adults > 0 ? (int)(((long)adults + 49) / 50) : 0;
                children -= matured;
                adults += matured - becameElder;
                elders += becameElder;
            }

            if (shortage > 0)
            {
                famineDeaths = (int)Math.Clamp(((long)shortage + 2) / 3, 0L, (long)population);
                population -= famineDeaths;
                deaths += famineDeaths;
                var removed = DistributeDeathsProportionally(famineDeaths, children, adults, elders);
                children = removed.Children;
                adults = removed.Adults;
                elders = removed.Elders;
            }
            var nutrition = home.Population == 0 ? 0 :
                (int)Math.Clamp((long)Math.Max(0, home.Grain - eaten) * 100 /
                    Math.Max(1L, (long)home.Population * 3), 0L, 100L);
            var infirmaryCount = candidate.BuildingItems.Count(building =>
                building.RegionId == home.RegionId && building.Type == BuildingType.Infirmary &&
                building.Condition >= 30);
            var medicalSkill = (int)Math.Min(1000L, candidate.Society.People
                .Where(person => person.Active && person.RegionId == home.RegionId)
                .Sum(person => (long)person.SkillRank(SocietySkill.Medicine) +
                    person.SkillRank(SocietySkill.Herbalism) / 2L +
                    person.SkillRank(SocietySkill.PublicHealth) / 2L));
            var weatherPressure = environment.Weather switch
            {
                WorldWeather.Storm => 2,
                WorldWeather.Drought => 1,
                _ => 0
            };
            var nutritionPressure = nutrition < 25 ? 3 : nutrition < 50 ? 1 : -1;
            var sanitationPressure = priorHealth.Sanitation < 30 ? 2 :
                priorHealth.Sanitation < 60 ? 1 : -1;
            var regionalDisease = candidate.Society.Households
                .Where(other => other.RegionId == home.RegionId)
                .Select(other => candidate.HealthItems.FirstOrDefault(record =>
                    record.HouseholdId == other.Id)?.DiseaseBurden ?? 10)
                .DefaultIfEmpty(10).Average();
            var contagionPressure = regionalDisease >= 70 ? 2 : regionalDisease >= 50 ? 1 : 0;
            var outbreakRoll = (int)(((long)home.Id.Sum(character => (int)character) +
                (long)candidate.Society.WeatherSeed * 17 + (long)context.Day.Value * 13) % 100);
            var outbreakRisk = Math.Clamp(priorHealth.DiseaseBurden - 30 +
                (50 - priorHealth.Sanitation) / 2, 0, 60);
            var outbreak = context.Day.Value % 180 == 0 &&
                priorHealth.LastOutbreakDay < context.Day.Value && outbreakRoll < outbreakRisk;
            var outbreakPressure = outbreak ? 8 : 0;
            var medicalRelief = (int)Math.Min(4L, (long)infirmaryCount * 2 + medicalSkill / 3L);
            var diseaseBurden = Math.Clamp(priorHealth.DiseaseBurden +
                weatherPressure + nutritionPressure + sanitationPressure +
                contagionPressure + outbreakPressure - medicalRelief, 0, 100);
            if (outbreak)
                healthEvents.Add(new WorldEvent(
                    $"tick:{context.TickId}:health-outbreak:{home.Id}", context.Day,
                    "health_outbreak_detected", home.Id,
                    $"家庭 {home.Id} 出现季节性疾病暴发，疾病负担上升"));
            var sanitation = Math.Clamp(priorHealth.Sanitation +
                (infirmaryCount > 0 ? 1 : 0) +
                (candidate.Society.People.Any(person => person.Active &&
                    person.RegionId == home.RegionId &&
                    person.SkillRank(SocietySkill.PublicHealth) >= 3) ? 1 : 0) -
                (environment.Weather == WorldWeather.Storm ? 1 : 0), 0, 100);

            if (diseaseBurden >= 85 && population > 0)
            {
                var diseaseDeaths = (int)Math.Clamp(
                    ((long)population * (diseaseBurden - 80) + 999) / 1000,
                    1L, Math.Max(1L, population));
                diseaseDeaths = Math.Min(population, diseaseDeaths);
                population -= diseaseDeaths;
                deaths += diseaseDeaths;
                var removed = DistributeDeathsProportionally(
                    diseaseDeaths, children, adults, elders);
                children = removed.Children;
                adults = removed.Adults;
                elders = removed.Elders;
            }

            if (deaths > 0)
            {
                var residents = candidate.Society.People
                    .Where(person => person.Active && person.HouseholdId == home.Id)
                    .OrderBy(person => candidate.PersonProfileItems
                        .FirstOrDefault(profile => profile.PersonId == person.Id)?.Health ?? 100)
                    .ThenBy(person => candidate.PersonProfileItems
                        .FirstOrDefault(profile => profile.PersonId == person.Id)?.BirthDay ?? 1)
                    .ThenBy(person => person.Id, StringComparer.Ordinal)
                    .Take(deaths).ToArray();
                foreach (var resident in residents)
                {
                    var priorProfile = candidate.PersonProfileItems
                        .FirstOrDefault(profile => profile.PersonId == resident.Id);
                    var deceasedProfile = (priorProfile ?? new PersonLifeProfile(
                        resident.Id, BirthDay: (int)Math.Clamp((long)context.Day.Value - (long)(home.AgeYears > 0 ? home.AgeYears : 25) * 360, int.MinValue, int.MaxValue),
                        Health: Math.Clamp(100 - priorHealth.DiseaseBurden / 2, 0, 100)))
                        with
                        {
                            DeathDay = context.Day.Value,
                            DeathCause = famineDeaths > 0 ? "饥荒" : "疾病",
                            Employment = EmploymentStatus.Retired,
                            LastAgedDay = context.Day.Value,
                            Stage = LifeStage.Deceased
                        };
                    personUpdates[resident.Id] = resident with { Active = false, Energy = 0 };
                    profileUpdates[resident.Id] = deceasedProfile;
                    healthEvents.Add(new WorldEvent(
                        $"tick:{context.TickId}:person-death:{resident.Id}", context.Day,
                        "person_died", resident.Id,
                        $"人物 {resident.Name} 因家庭{deceasedProfile.DeathCause}人口结算死亡"));
                }
            }

            if ((long)children + adults + elders != population)
                throw new InvalidOperationException("家庭年龄结构与人口总数不一致：" + home.Id);

            households.Add(home with
            {
                Grain = home.Grain - eaten,
                Population = population,
                AgeYears = checked(home.AgeYears + (yearEnd ? 1 : 0)),
                ChildCount = children,
                AdultCount = adults,
                ElderCount = elders
            });
            healthUpdates[home.Id] = priorHealth with
            {
                DiseaseBurden = diseaseBurden,
                Sanitation = sanitation,
                Nutrition = nutrition,
                LastUpdatedDay = context.Day.Value,
                LastOutbreakDay = outbreak ? context.Day.Value : priorHealth.LastOutbreakDay
            };
        }

        var householdChanges = households.ToDictionary(home => home.Id, home => new
        {
            GrainConsumed = candidate.Society.Households.Single(source => source.Id == home.Id).Grain - home.Grain,
            home.Population, home.AgeYears, home.ChildCount, home.AdultCount, home.ElderCount
        }, StringComparer.Ordinal);
        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            Society = current.Society with
            {
                Households = current.Society.Households.Select(home =>
                {
                    if (!householdChanges.TryGetValue(home.Id, out var change)) return home;
                    return home with
                    {
                        Grain = home.Grain - change.GrainConsumed,
                        Population = change.Population,
                        AgeYears = change.AgeYears,
                        ChildCount = change.ChildCount,
                        AdultCount = change.AdultCount,
                        ElderCount = change.ElderCount
                    };
                }).ToArray(),
                People = candidate.Society.People.Select(person =>
                    personUpdates.TryGetValue(person.Id, out var updated) ? updated : person).ToArray()
            },
            Health = current.HealthItems.Select(record =>
                healthUpdates.TryGetValue(record.HouseholdId, out var updated) ? updated : record)
                .Concat(healthUpdates.Values.Where(updated =>
                    !current.HealthItems.Any(record => record.HouseholdId == updated.HouseholdId)))
                .ToArray(),
            PersonProfiles = candidate.PersonProfileItems
                .Where(profile => !profileUpdates.ContainsKey(profile.PersonId))
                .Concat(profileUpdates.Values).ToArray(),
            Events = current.EventItems.Concat(migration.Events.Concat(healthEvents).Select(item =>
                new WorldEventRecord(item.EventId, item.Day.Value, item.EventType, item.Payload, item.AggregateId))).ToArray()
        }, migration.Events.Concat(healthEvents).ToArray());
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:population", context.Day,
            "population_settled", "population", "家庭口粮、年龄结构及饥荒/疾病死亡与个体档案同步完成")
    ];

    private static (int Children, int Adults, int Elders) DistributeDeathsProportionally(
        int deaths, int children, int adults, int elders)
    {
        var counts = new[] { children, adults, elders };
        var total = checked(children + adults + elders);
        if (deaths <= 0 || total <= 0) return (children, adults, elders);
        if (deaths > total) throw new InvalidOperationException("人口死亡数量超过现有人口");

        var removed = counts.Select(count => (int)((long)deaths * count / total)).ToArray();
        var remaining = deaths - removed.Sum();
        for (var index = 0; index < counts.Length && remaining > 0; index++)
        {
            var available = counts[index] - removed[index];
            var extra = Math.Min(available, remaining);
            removed[index] += extra;
            remaining -= extra;
        }
        if (remaining != 0) throw new InvalidOperationException("年龄组死亡分配不守恒");
        return (children - removed[0], adults - removed[1], elders - removed[2]);
    }
}

/// <summary>
/// Seasonal agricultural production from registered household farmland.
/// The deterministic weather function matches the legacy valley simulation.
/// </summary>
public sealed class AgricultureDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "agriculture";
    public int Order => 2;
    public IReadOnlyList<string> DependsOn => ["population"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var day = context.Day.Value;
        if (day % 90 != 0)
            return new WorldTickProposal<IntegratedWorldState>(current => current);

        var environment = WorldEnvironmentRules.ForDay(candidate.Society.WeatherSeed, day);
        var weatherFactor = WorldEnvironmentRules.AgriculturalWeatherFactor(environment.Weather);
        var seasonFactor = WorldEnvironmentRules.AgriculturalSeasonFactor(environment.Season);
        var households = candidate.Society.Households.Select(home =>
        {
            var farms = candidate.LandItems.Where(parcel =>
                parcel.OwnerId == home.Id && parcel.RegionId == home.RegionId &&
                parcel.Use == LandUse.Farmland && parcel.ReservedByProjectId is null).ToArray();
            var area = farms.Sum(parcel => parcel.Area);
            if (area <= 0 || home.LastHarvestDay > 0 && day - home.LastHarvestDay < 90)
                return home;
            var farmers = candidate.Society.People.Where(person =>
                person.Active && person.RegionId == home.RegionId &&
                person.HouseholdId == home.Id && person.Role == SocietyRole.Farmer).ToArray();
            if (farmers.Length == 0) return home;
            var skill = farmers.Sum(person => person.Skill + person.SkillRank(SocietySkill.Agriculture));
            var quality = farms.Sum(parcel => parcel.Area *
                Math.Clamp(parcel.Quality + parcel.Irrigation / 4, 0, 100)) / area;
            var yield = checked(area * (weatherFactor + skill) * seasonFactor * quality / 50);
            return home with
            {
                Grain = checked(home.Grain + yield),
                LastHarvestDay = day
            };
        }).ToArray();

        var harvests = households
            .Where(home => home.LastHarvestDay == day)
            .ToDictionary(home => home.Id, home => new
            {
                GrainAdded = home.Grain - candidate.Society.Households.Single(source => source.Id == home.Id).Grain,
                home.LastHarvestDay
            }, StringComparer.Ordinal);
        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            Society = current.Society with
            {
                Households = current.Society.Households.Select(home =>
                {
                    if (!harvests.TryGetValue(home.Id, out var harvest)) return home;
                    return home with
                    {
                        Grain = checked(home.Grain + harvest.GrainAdded),
                        LastHarvestDay = harvest.LastHarvestDay
                    };
                }).ToArray()
            }
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:agriculture", context.Day,
            "agriculture_settled", "agriculture", "季节性耕作与粮食产出结算完成")
    ];
}

/// <summary>
/// Regional grain markets, double-entry settlement, debt, rent, tax and storage dynamics.
/// Every change is calculated from one immutable snapshot and merged by owned aggregate fields.
/// </summary>
public sealed class EconomyDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "economy";
    public int Order => 3;
    public IReadOnlyList<string> DependsOn => ["agriculture"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var day = context.Day.Value;
        var environment = WorldEnvironmentRules.ForDay(candidate.Society.WeatherSeed, day);
        var baseLossRate = WorldEnvironmentRules.StorageLossRate(environment);

        var market = EconomicLedgerEngine.ClearMarket(
            candidate.EconomicAccountItems,
            candidate.EconomicLedgerItems,
            candidate.EconomicInventoryItems,
            candidate.MarketOrderItems,
            day);
        var leases = EconomicLedgerEngine.SettleDueLeases(
            market.Accounts,
            market.Entries,
            candidate.LandLeaseItems,
            day);
        var debts = EconomicLedgerEngine.AccrueAndSettleDebts(
            leases.Accounts,
            leases.Entries,
            candidate.EconomicDebtItems,
            day);

        var workingAccounts = debts.Accounts;
        var workingLedger = debts.Entries;
        var taxChanges = new Dictionary<string, int>(StringComparer.Ordinal);
        var warehouseTaxReceipts = new Dictionary<string, int>(StringComparer.Ordinal);
        if (day % 90 == 0)
        {
            foreach (var home in candidate.Society.Households.OrderBy(item => item.Id, StringComparer.Ordinal))
            {
                if (home.LastTaxDay > 0 && day - home.LastTaxDay < 90) continue;
                var farmland = candidate.LandItems.Where(parcel =>
                    parcel.OwnerId == home.Id && parcel.RegionId == home.RegionId &&
                    parcel.Use == LandUse.Farmland && parcel.ReservedByProjectId is null)
                    .Sum(parcel => parcel.Area);
                var gross = checked(farmland * home.TaxRate / 10);
                if (gross <= 0) continue;

                var region = candidate.Society.Regions.FirstOrDefault(item => item.Id == home.RegionId);
                if (region?.TreasuryAccountId is null || region.FiscalExpenseAccountId is null) continue;
                var grainAfterRations = home.Grain - Math.Min(home.Grain, home.Population);
                var governanceSkill = candidate.Society.People
                    .Where(person => person.Active && person.RegionId == home.RegionId &&
                        person.Role == SocietyRole.Official)
                    .Sum(person => person.SkillRank(SocietySkill.Governance));
                var maximumCost = Math.Max(1, candidate.Society.TaxCost + gross / 5);
                var cost = Math.Clamp(candidate.Society.TaxCost + gross / 5 - governanceSkill / 10,
                    1, maximumCost);
                var net = Math.Max(0, gross - cost);
                var warehouse = warehouseTaxReceipts.GetValueOrDefault(region.Id, region.Warehouse);
                if (grainAfterRations < gross || region.Capacity - warehouse < net) continue;

                var transfer = EconomicLedgerEngine.Transfer(
                    workingAccounts, workingLedger, $"tax:{home.Id}:{day}", day,
                    region.TreasuryAccountId, region.FiscalExpenseAccountId,
                    cost, "tax_collection_cost", home.Id);
                if (!transfer.Success) continue;

                workingAccounts = transfer.Accounts;
                workingLedger = transfer.Entries;
                taxChanges[home.Id] = gross;
                warehouseTaxReceipts[region.Id] = checked(warehouse + net);
            }
        }

        var regionChanges = candidate.Society.Regions.ToDictionary(region => region.Id, region =>
        {
            var warehouseBeforeLoss = warehouseTaxReceipts.GetValueOrDefault(region.Id, region.Warehouse);
            var lossRate = Math.Clamp(baseLossRate - region.StorageProtection, 0, baseLossRate);
            var loss = warehouseBeforeLoss * lossRate / 100;
            var supply = checked(warehouseBeforeLoss + region.Market);
            var demand = checked(region.DemandBonus + region.ConstructionDemand +
                candidate.Society.Households.Where(home => home.RegionId == region.Id)
                    .Sum(home => home.Population));
            var target = Math.Clamp(region.BasePrice * (demand + 1) / (supply + 1),
                1, checked(region.BasePrice * 4));
            return new
            {
                WarehouseDelta = warehouseBeforeLoss - loss - region.Warehouse,
                Price = (region.Price * 3 + target) / 4
            };
        }, StringComparer.Ordinal);

        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            Society = current.Society with
            {
                Households = current.Society.Households.Select(home =>
                    taxChanges.TryGetValue(home.Id, out var gross)
                        ? home with { Grain = home.Grain - gross, LastTaxDay = day }
                        : home).ToArray(),
                Regions = current.Society.Regions.Select(region =>
                {
                    var change = regionChanges[region.Id];
                    return region with
                    {
                        Warehouse = checked(region.Warehouse + change.WarehouseDelta),
                        Price = change.Price
                    };
                }).ToArray()
            },
            EconomicAccounts = workingAccounts,
            EconomicLedger = workingLedger,
            EconomicInventories = market.Inventories,
            MarketOrders = market.Orders,
            LandLeases = leases.Leases,
            EconomicDebts = debts.Debts
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:economy", context.Day,
            "regional_economy_settled", "economy", "区域粮食损耗、供需与价格收敛结算完成")
    ];
}
