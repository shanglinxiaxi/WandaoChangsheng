namespace Wandao.Domain;

/// <summary>
/// Cross-cutting society settlement. Each concern owns its own records; this phase only
/// produces local deltas for life history, family unions, employment, healthcare and regional feedback.
/// </summary>
public sealed class SocietyDynamicsDailyPhase : IWorldSequentialTickPhase<IntegratedWorldState>
{
    public string PhaseId => "society";
    public int Order => 7;
    public IReadOnlyList<string> DependsOn => ["cultivation"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        ExecuteWithEvents(candidate, context).State;

    public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var proposal = Propose(candidate, context);
        return (proposal.Apply(candidate), proposal.Events);
    }

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var day = context.Day.Value;
        var profiles = snapshot.PersonProfileItems.ToDictionary(item => item.PersonId, StringComparer.Ordinal);
        var people = snapshot.Society.People.ToDictionary(item => item.Id, StringComparer.Ordinal);
        var households = snapshot.Society.Households.ToDictionary(item => item.Id, StringComparer.Ordinal);
        var healthByHome = snapshot.HealthItems.ToDictionary(item => item.HouseholdId, StringComparer.Ordinal);
        var newEvents = new List<WorldEvent>();
        var unions = snapshot.FamilyUnionItems.ToList();
        var inheritances = snapshot.InheritanceRecordItems.ToList();
        var inheritedInventories = snapshot.InheritedInventoryItems.ToList();
        var inventories = snapshot.EconomicInventoryItems.ToList();
        var contracts = snapshot.EmploymentContractItems.ToList();
        var markets = new List<RegionalLaborMarket>();
        var migration = snapshot.MigrationRecordItems.ToList();
        var accounts = snapshot.EconomicAccountItems.ToArray();
        var ledger = snapshot.EconomicLedgerItems.ToArray();
        var stockMap = snapshot.StockItems.ToDictionary(
            stock => stock.RegionId,
            stock => stock.Items.ToDictionary(item => item.Key, item => item.Value, StringComparer.Ordinal),
            StringComparer.Ordinal);
        var treatments = snapshot.MedicalTreatmentItems.ToArray();

        foreach (var person in snapshot.Society.People.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            var home = person.HouseholdId is not null && households.TryGetValue(person.HouseholdId, out var found)
                ? found : null;
            var health = home is not null && healthByHome.TryGetValue(home.Id, out var record)
                ? record : null;
            if (!profiles.TryGetValue(person.Id, out var profile))
            {
                var age = home is { AgeYears: > 0 } ? home.AgeYears : 25;
                profile = new PersonLifeProfile(
                    person.Id, BirthDay: (int)Math.Clamp((long)day - (long)age * 360, int.MinValue, int.MaxValue),
                    Employment: EmploymentStatus.Unemployed,
                    Health: health is null ? 100 : Math.Clamp(100 - health.DiseaseBurden / 2, 1, 100),
                    LastAgedDay: day);
            }
            else
            {
                var healthDelta = health is null ? 0 :
                    health.DiseaseBurden >= 85 ? -2 :
                    health.DiseaseBurden >= 60 ? -1 :
                    health.Sanitation < 30 ? -1 :
                    health.Nutrition >= 60 && health.Sanitation >= 60 ? 1 : 0;
                profile = profile with
                {
                    Health = Math.Clamp(profile.Health + healthDelta, 0, 100),
                    LastAgedDay = day
                };
            }

            var ageYears = (int)Math.Clamp(((long)day - profile.BirthDay) / 360L, 0L, int.MaxValue);
            profile = profile with
            {
                Stage = profile.DeathDay is not null ? LifeStage.Deceased :
                    ageYears < 16 ? LifeStage.Child : ageYears < 65 ? LifeStage.Adult : LifeStage.Elder,
                Fertility = ageYears >= 50 ? 0 :
                    ageYears >= 40 ? Math.Min(profile.Fertility, 20) : profile.Fertility
            };
            var shouldDie = profile.DeathDay is null &&
                (ageYears >= 95 || profile.Health == 0 &&
                    (health is null || health.DiseaseBurden < 85));
            if (shouldDie)
            {
                profile = profile with
                {
                    DeathDay = day,
                    DeathCause = profile.Health == 0 ? "疾病或健康衰竭" : "高龄",
                    Employment = EmploymentStatus.Retired,
                    Stage = LifeStage.Deceased
                };
                people[person.Id] = person with { Active = false, Energy = 0 };
                if (home is not null && home.Population > 0)
                {
                    var child = ageYears < 16 && home.ChildCount > 0 ? 1 : 0;
                    var elder = ageYears >= 65 && home.ElderCount > 0 ? 1 : 0;
                    var adult = ageYears is >= 16 and < 65 && home.AdultCount > 0 ? 1 : 0;
                    if (child + adult + elder == 0)
                    {
                        if (home.AdultCount >= home.ChildCount && home.AdultCount >= home.ElderCount) adult = 1;
                        else if (home.ChildCount >= home.ElderCount) child = 1;
                        else elder = 1;
                    }
                    households[home.Id] = home with
                    {
                        Population = Math.Max(0, home.Population - 1),
                        ChildCount = Math.Max(0, home.ChildCount - child),
                        AdultCount = Math.Max(0, home.AdultCount - adult),
                        ElderCount = Math.Max(0, home.ElderCount - elder)
                    };
                }
                newEvents.Add(Event(context, $"death:{person.Id}", "person_died",
                    person.Id, $"{person.Name} 于第 {day} 日去世"));
            }
            profiles[person.Id] = profile;
        }

        foreach (var deceased in profiles.Values.Where(profile => profile.DeathDay == day)
            .OrderBy(profile => profile.PersonId, StringComparer.Ordinal).ToArray())
        {
            var heir = FindHeir(deceased, profiles, day);
            if (heir is null || !people.TryGetValue(deceased.PersonId, out var deceasedPerson) ||
                deceasedPerson.EconomicAccountId is null ||
                !people.TryGetValue(heir.PersonId, out var heirPerson) ||
                heirPerson.EconomicAccountId is null ||
                inheritances.Any(record => record.DeceasedPersonId == deceased.PersonId))
                continue;
            var source = accounts.FirstOrDefault(account => account.Id == deceasedPerson.EconomicAccountId);
            if (source is null) continue;
            var separateAccounts = source.Id != heirPerson.EconomicAccountId;
            var amount = separateAccounts
                ? source.Balance > 0 ? source.Balance :
                    source.Balance == long.MinValue ? long.MaxValue : Math.Abs(source.Balance)
                : 0;
            var liability = separateAccounts && source.Balance < 0;
            var entryId = "inheritance:" + deceased.PersonId + ":" + heir.PersonId + ":" + day;
            if (separateAccounts && source.Balance != 0)
            {
                var transfer = liability
                    ? EconomicLedgerEngine.Transfer(accounts, ledger, entryId, day,
                        heirPerson.EconomicAccountId, source.Id, amount,
                        "inheritance_liability", deceased.PersonId)
                    : EconomicLedgerEngine.Transfer(accounts, ledger, entryId, day,
                        source.Id, heirPerson.EconomicAccountId, amount,
                        "inheritance_asset", deceased.PersonId);
                if (!transfer.Success) continue;
                accounts = transfer.Accounts.ToArray();
                ledger = transfer.Entries.ToArray();
            }

            long movedInventory = 0;
            foreach (var item in (separateAccounts
                ? inventories.Where(item => item.AccountId == source.Id && item.Quantity > 0).ToArray()
                : Array.Empty<EconomicInventory>()))
            {
                var sourceIndex = inventories.FindIndex(existing =>
                    existing.AccountId == source.Id && existing.CommodityId == item.CommodityId);
                if (sourceIndex < 0) continue;
                inventories.RemoveAt(sourceIndex);
                var targetIndex = inventories.FindIndex(existing =>
                    existing.AccountId == heirPerson.EconomicAccountId &&
                    existing.CommodityId == item.CommodityId);
                if (targetIndex >= 0)
                {
                    inventories[targetIndex] = inventories[targetIndex] with
                    {
                        Quantity = checked(inventories[targetIndex].Quantity + item.Quantity)
                    };
                }
                else inventories.Add(new EconomicInventory(
                    heirPerson.EconomicAccountId, item.CommodityId, item.Quantity));
                movedInventory = checked(movedInventory + item.Quantity);
                inheritedInventories.Add(new InheritedInventoryRecord(
                    entryId + ":inventory:" + item.CommodityId, entryId,
                    item.CommodityId, item.Quantity, source.Id,
                    heirPerson.EconomicAccountId, day));
            }

            if (deceasedPerson.HouseholdId is not null &&
                households.TryGetValue(deceasedPerson.HouseholdId, out var ownerHome) &&
                ownerHome.OwnerId == deceased.PersonId)
                households[ownerHome.Id] = ownerHome with { OwnerId = heir.PersonId };
            if (amount > 0 || movedInventory > 0)
                inheritances.Add(new InheritanceRecord(
                    entryId, deceased.PersonId, heir.PersonId, source.Id,
                    heirPerson.EconomicAccountId, amount, day, liability));
        }

        foreach (var union in unions.Where(item => item.Status == FamilyUnionStatus.Active &&
            (profiles.GetValueOrDefault(item.FirstPersonId)?.DeathDay is not null ||
             profiles.GetValueOrDefault(item.SecondPersonId)?.DeathDay is not null)).ToArray())
        {
            var index = unions.FindIndex(item => item.Id == union.Id);
            unions[index] = union with { Status = FamilyUnionStatus.Dissolved, EndDay = day };
            var survivorId = profiles[union.FirstPersonId].DeathDay is null
                ? union.FirstPersonId : union.SecondPersonId;
            if (profiles.TryGetValue(survivorId, out var survivor))
                profiles[survivorId] = survivor with { SpouseId = null };
            var deceasedId = survivorId == union.FirstPersonId
                ? union.SecondPersonId : union.FirstPersonId;
            if (profiles.TryGetValue(deceasedId, out var deceasedProfile))
                profiles[deceasedId] = deceasedProfile with { SpouseId = null };
            newEvents.Add(Event(context, "union-dissolved:" + union.Id, "family_union_dissolved",
                union.Id, "家庭关系 " + union.Id + " 因成员去世而解除"));
        }

        if (day % 360 == 0)
        {
            var paired = unions.Where(union => union.Status == FamilyUnionStatus.Active)
                .SelectMany(union => new[] { union.FirstPersonId, union.SecondPersonId })
                .ToHashSet(StringComparer.Ordinal);
            var eligible = profiles.Values
                .Where(profile => profile.DeathDay is null && profile.SpouseId is null &&
                    !paired.Contains(profile.PersonId) && ((long)day - profile.BirthDay) / 360L >= 18 &&
                    profile.Sex != PersonSex.Unknown &&
                    people.TryGetValue(profile.PersonId, out var person) && person.Active &&
                    person.HouseholdId is not null)
                .OrderBy(profile => profile.PersonId, StringComparer.Ordinal).ToArray();
            var used = new HashSet<string>(StringComparer.Ordinal);
            foreach (var first in eligible)
            {
                if (!used.Add(first.PersonId)) continue;
                var firstPerson = people[first.PersonId];
                var second = eligible.FirstOrDefault(candidate =>
                    !used.Contains(candidate.PersonId) && candidate.Sex != first.Sex &&
                    people[candidate.PersonId].RegionId == firstPerson.RegionId);
                if (second is null) { used.Remove(first.PersonId); continue; }
                used.Add(second.PersonId);
                var householdId = firstPerson.HouseholdId!;
                var unionId = $"union:{first.PersonId}:{second.PersonId}:{day}";
                profiles[first.PersonId] = first with { SpouseId = second.PersonId };
                profiles[second.PersonId] = second with { SpouseId = first.PersonId };
                unions.Add(new FamilyUnion(unionId, first.PersonId, second.PersonId,
                    householdId, day));
                newEvents.Add(Event(context, $"marriage:{unionId}", "family_union_formed",
                    unionId, $"人物 {first.PersonId} 与 {second.PersonId} 建立家庭关系"));
            }
        }

        if (day % 360 == 0)
        {
            foreach (var union in unions.Where(item => item.Status == FamilyUnionStatus.Active &&
                item.StartDay < day).OrderBy(item => item.Id, StringComparer.Ordinal))
            {
                if (!profiles.TryGetValue(union.FirstPersonId, out var first) ||
                    !profiles.TryGetValue(union.SecondPersonId, out var second) ||
                    first.DeathDay is not null || second.DeathDay is not null ||
                    first.Fertility + second.Fertility < 80 ||
                    !households.TryGetValue(union.HouseholdId, out var home) ||
                    home.Grain < home.Population * 2)
                    continue;
                var roll = StableRoll(union.Id, snapshot.Society.WeatherSeed, day);
                if (roll >= Math.Min(90, (first.Fertility + second.Fertility) / 2))
                    continue;
                var childId = $"person:birth:{union.Id}:{day}";
                if (people.ContainsKey(childId) || profiles.ContainsKey(childId)) continue;
                var mother = first.Sex == PersonSex.Female ? first : second;
                var father = first.Sex == PersonSex.Male ? first : second;
                var child = new Person(childId, "新生儿", SocietyRole.Farmer,
                    people[union.FirstPersonId].RegionId, union.HouseholdId, Energy: 0);
                people[childId] = child;
                profiles[childId] = new PersonLifeProfile(
                    childId, StableRoll(childId, snapshot.Society.WeatherSeed, day) % 2 == 0
                        ? PersonSex.Female : PersonSex.Male,
                    day, father.PersonId, mother.PersonId, Health: 100,
                    Fertility: 50, LastAgedDay: day, Stage: LifeStage.Child);
                households[home.Id] = home with
                {
                    Population = checked(home.Population + 1),
                    ChildCount = checked(home.ChildCount + 1)
                };
                newEvents.Add(Event(context, $"birth:{childId}", "person_born",
                    childId, $"家庭 {home.Id} 迎来新生儿"));
            }
        }

        foreach (var region in snapshot.Society.Regions.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            var farmerDemand = (int)Math.Clamp(snapshot.LandItems.Where(parcel =>
                    parcel.RegionId == region.Id && parcel.Use == LandUse.Farmland &&
                    parcel.ReservedByProjectId is null).Sum(parcel => (long)parcel.Area) * 2L,
                0L, 100000L);
            var merchantDemand = (int)Math.Clamp(snapshot.BuildingItems.Where(building =>
                    building.RegionId == region.Id && building.Type == BuildingType.Workshop)
                .Sum(building => (long)building.Level * 2), 0L, 100000L);
            var carrierDemand = snapshot.Society.Tasks.Count(task => task.RegionId == region.Id &&
                task.Action == SocietyAction.Transport && !snapshot.Society.CompletedTaskIds.Contains(task.Id));
            var officialDemand = (int)Math.Clamp(snapshot.BuildingItems.Where(building =>
                    building.RegionId == region.Id &&
                    building.Type is BuildingType.Academy or BuildingType.Infirmary)
                .Sum(building => (long)building.Level) +
                snapshot.ProjectItems.Count(project => project.RegionId == region.Id &&
                    !project.Defaulted && project.Progress < 100), 0L, 100000L);
            var demand = (long)farmerDemand + merchantDemand + carrierDemand + officialDemand;
            var supply = profiles.Values.Count(profile =>
                profile.DeathDay is null && ((long)day - profile.BirthDay) / 360L is >= 16 and < 65 &&
                people.TryGetValue(profile.PersonId, out var person) && person.Active &&
                person.RegionId == region.Id && profile.Health >= 20);

            var treasury = region.TreasuryAccountId is null ? null :
                accounts.FirstOrDefault(account => account.Id == region.TreasuryAccountId && account.Active);
            if (treasury is not null)
            {
                var availablePayroll = Math.Max(0m,
                    (decimal)treasury.Balance + treasury.CreditLimit -
                    contracts.Where(contract => contract.Active &&
                        contract.EmployerAccountId == treasury.Id)
                        .Sum(contract => (decimal)contract.DailyWage));
                var dailyWage = Math.Max(1, region.WageIndex / 10);
                var alreadyEmployed = contracts.Where(contract => contract.Active)
                    .Select(contract => contract.PersonId).ToHashSet(StringComparer.Ordinal);
                var roleDemand = new Dictionary<SocietyRole, int>
                {
                    [SocietyRole.Farmer] = farmerDemand,
                    [SocietyRole.Merchant] = merchantDemand,
                    [SocietyRole.Carrier] = carrierDemand,
                    [SocietyRole.Official] = officialDemand
                };
                foreach (var role in new[]
                {
                    SocietyRole.Farmer, SocietyRole.Merchant,
                    SocietyRole.Carrier, SocietyRole.Official
                })
                {
                    var employedInRole = contracts.Where(contract => contract.Active &&
                            contract.RegionId == region.Id && RoleForSkill(contract.PrimarySkill) == role)
                        .Select(contract => contract.PersonId).Distinct(StringComparer.Ordinal).Count();
                    var vacanciesForRole = Math.Max(0, roleDemand[role] - employedInRole);
                    if (vacanciesForRole == 0) continue;
                    var candidates = profiles.Values.Where(profile =>
                            profile.DeathDay is null && profile.Employment != EmploymentStatus.Retired &&
                            ((long)day - profile.BirthDay) / 360L is >= 16 and < 65 && profile.Health >= 20 &&
                            !alreadyEmployed.Contains(profile.PersonId) &&
                            people.TryGetValue(profile.PersonId, out var person) && person.Active &&
                            person.RegionId == region.Id && person.Energy > 0 &&
                            person.EconomicAccountId is not null &&
                            person.EconomicAccountId != region.TreasuryAccountId &&
                            RoleForSkill(PrimarySkill(person)) == role)
                        .OrderByDescending(profile => BestSkill(people[profile.PersonId]))
                        .ThenByDescending(profile => profile.Health)
                        .ThenByDescending(profile => people[profile.PersonId].Energy)
                        .ThenBy(profile => people[profile.PersonId].Workload)
                        .ThenBy(profile => profile.PersonId, StringComparer.Ordinal)
                        .Take(vacanciesForRole).ToArray();
                    foreach (var candidate in candidates)
                    {
                        if (availablePayroll < dailyWage) break;
                        var worker = people[candidate.PersonId];
                        var skill = PrimarySkill(worker);
                        var contractId = $"employment:{worker.Id}:{day}";
                        if (contracts.Any(contract => contract.Id == contractId)) continue;
                        contracts.Add(new EmploymentContract(
                            contractId, worker.Id, region.Id, treasury.Id,
                            dailyWage, skill, day));
                        availablePayroll -= dailyWage;
                        profiles[worker.Id] = candidate with { Employment = EmploymentStatus.Employed };
                        people[worker.Id] = worker with { Role = role };
                        alreadyEmployed.Add(worker.Id);
                    }
                }
            }

            foreach (var contract in contracts.Where(contract => contract.Active &&
                contract.RegionId == region.Id).OrderBy(contract => contract.Id, StringComparer.Ordinal).ToArray())
            {
                var worker = people.GetValueOrDefault(contract.PersonId);
                var profile = profiles.GetValueOrDefault(contract.PersonId);
                if (worker is null || profile is null || !worker.Active || profile.DeathDay is not null ||
                    profile.Health < 20 || worker.RegionId != region.Id || worker.EconomicAccountId is null)
                {
                    var contractIndex = contracts.FindIndex(item => item.Id == contract.Id);
                    contracts[contractIndex] = contract with { Active = false, EndDay = day };
                    if (profile is not null)
                        profiles[contract.PersonId] = profile with { Employment = EmploymentStatus.Unemployed };
                    continue;
                }
                if (contract.DailyWage > 0)
                {
                    var payroll = EconomicLedgerEngine.Transfer(
                        accounts, ledger, $"payroll:{contract.Id}:{day}", day,
                        contract.EmployerAccountId, worker.EconomicAccountId,
                        contract.DailyWage, "daily_wage", contract.Id);
                    if (!payroll.Success)
                    {
                        var contractIndex = contracts.FindIndex(item => item.Id == contract.Id);
                        contracts[contractIndex] = contract with { Active = false, EndDay = day };
                        profiles[contract.PersonId] = profile with { Employment = EmploymentStatus.Unemployed };
                        continue;
                    }
                    accounts = payroll.Accounts.ToArray();
                    ledger = payroll.Entries.ToArray();
                    newEvents.Add(Event(context, $"payroll:{contract.Id}", "wage_paid",
                        contract.PersonId, $"人物 {contract.PersonId} 获得当日工资 {contract.DailyWage}"));
                }
                profiles[contract.PersonId] = profile with { Employment = EmploymentStatus.Employed };
                people[contract.PersonId] = worker with { Role = RoleForSkill(contract.PrimarySkill) };
            }

            var regionalPeople = people.Values.Where(person => person.Active &&
                person.RegionId == region.Id).ToArray();
            var activeContracts = contracts.Where(contract => contract.Active &&
                contract.RegionId == region.Id &&
                regionalPeople.Any(person => person.Id == contract.PersonId)).ToArray();
            var farmerEmployed = activeContracts.Where(contract =>
                RoleForSkill(contract.PrimarySkill) == SocietyRole.Farmer)
                .Select(contract => contract.PersonId).Distinct(StringComparer.Ordinal).Count();
            var merchantEmployed = activeContracts.Where(contract =>
                RoleForSkill(contract.PrimarySkill) == SocietyRole.Merchant)
                .Select(contract => contract.PersonId).Distinct(StringComparer.Ordinal).Count();
            var carrierEmployed = activeContracts.Where(contract =>
                RoleForSkill(contract.PrimarySkill) == SocietyRole.Carrier)
                .Select(contract => contract.PersonId).Distinct(StringComparer.Ordinal).Count();
            var officialEmployed = activeContracts.Where(contract =>
                RoleForSkill(contract.PrimarySkill) == SocietyRole.Official)
                .Select(contract => contract.PersonId).Distinct(StringComparer.Ordinal).Count();
            var farmerVacancies = Math.Max(0, farmerDemand - farmerEmployed);
            var merchantVacancies = Math.Max(0, merchantDemand - merchantEmployed);
            var carrierVacancies = Math.Max(0, carrierDemand - carrierEmployed);
            var officialVacancies = Math.Max(0, officialDemand - officialEmployed);
            var vacancies = farmerVacancies + merchantVacancies + carrierVacancies + officialVacancies;
            var employed = activeContracts.Select(contract => contract.PersonId)
                .Distinct(StringComparer.Ordinal).Count();
            var recentIn = recentPopulation(migration, region.Id, day, true);
            var recentOut = recentPopulation(migration, region.Id, day, false);
            var housingDemand = (int)Math.Clamp((long)recentIn + vacancies, 0L, int.MaxValue);
            var pressure = (int)Math.Clamp((long)recentIn - recentOut, -100L, 100L);
            var averageWage = activeContracts.Length == 0 ? Math.Max(1, region.WageIndex / 10) :
                (long)activeContracts.Average(contract => contract.DailyWage);
            markets.Add(new RegionalLaborMarket(
                region.Id, supply, Math.Min(supply, employed), vacancies,
                Math.Max(0, supply - Math.Min(supply, employed)), averageWage,
                housingDemand, pressure, day,
                farmerVacancies, merchantVacancies, carrierVacancies, officialVacancies,
                (int)Math.Clamp(demand, 0L, 400000L)));
        }

        var marketByRegion = markets.ToDictionary(item => item.RegionId, StringComparer.Ordinal);
        var regionChanges = snapshot.Society.Regions.ToDictionary(region => region.Id, region =>
        {
            var market = marketByRegion[region.Id];
            var netMigration = market.MigrationPressure;
            var inflow = recentPopulation(migration, region.Id, day, true);
            var outflow = recentPopulation(migration, region.Id, day, false);
            var landDemand = (int)Math.Clamp((long)inflow + market.Vacancies - outflow, 0L, 100000L);
            var wageTarget = (int)Math.Clamp(100L +
                (market.Vacancies - market.Unemployment) * 5L - (long)netMigration * 2L, 25L, 500L);
            var wagePressure = ConvergenceStep(region.WageIndex, wageTarget, 5);
            var housingTarget = (int)Math.Clamp(100L + (long)inflow * 2 +
                market.Vacancies - outflow, 10L, 10000L);
            var housingPrice = Math.Clamp(region.HousingPrice +
                ConvergenceStep(region.HousingPrice, housingTarget, 5), 10, 10000);
            var landTarget = (int)Math.Clamp(100L + (long)landDemand * 2 - outflow, 25L, 500L);
            var landPriceIndex = Math.Clamp(region.LandPriceIndex +
                ConvergenceStep(region.LandPriceIndex, landTarget, 5), 25, 500);
            var orderTarget = (int)Math.Clamp(60L + market.Vacancies / 2L -
                inflow - market.Unemployment / 2L, 0L, 100L);
            var orderDelta = ConvergenceStep(region.Order, orderTarget, 3);
            return region with
            {
                HousingDemand = market.HousingDemand,
                HousingPrice = housingPrice,
                LandDemand = landDemand,
                LandPriceIndex = landPriceIndex,
                WageIndex = Math.Clamp(region.WageIndex + wagePressure, 25, 500),
                LaborSupply = market.LaborSupply,
                LaborDemand = market.LaborDemand,
                MigrationInflow = inflow,
                MigrationOutflow = outflow,
                Order = Math.Clamp(region.Order + orderDelta, 0, 100),
                DemandBonus = Math.Clamp(region.DemandBonus +
                    Math.Clamp(Math.Max(0, netMigration + market.Vacancies / 2) - region.DemandBonus,
                        -5, 5), 0, 100000)
            };
        }, StringComparer.Ordinal);

        var treatmentUpdates = new Dictionary<string, HealthRecord>(StringComparer.Ordinal);
        var completedTreatments = new HashSet<string>(StringComparer.Ordinal);
        foreach (var treatment in treatments.Where(item =>
            item.Status == MedicalTreatmentStatus.Pending && item.ScheduledDay <= day)
            .OrderBy(item => item.ScheduledDay).ThenBy(item => item.Id, StringComparer.Ordinal))
        {
            if (!stockMap.TryGetValue(treatment.RegionId, out var stock) ||
                !stock.TryGetValue(treatment.MedicineId, out var quantity) ||
                quantity < treatment.Quantity ||
                !healthByHome.TryGetValue(treatment.HouseholdId, out var prior))
                continue;
            stock[treatment.MedicineId] = quantity - treatment.Quantity;
            var current = treatmentUpdates.GetValueOrDefault(treatment.HouseholdId, prior);
            treatmentUpdates[treatment.HouseholdId] = current with
            {
                DiseaseBurden = Math.Max(0, current.DiseaseBurden -
                    checked(treatment.DiseaseRelief * treatment.Quantity)),
                Sanitation = Math.Min(100, current.Sanitation +
                    checked(treatment.SanitationRelief * treatment.Quantity)),
                LastUpdatedDay = day
            };
            completedTreatments.Add(treatment.Id);
            newEvents.Add(Event(context, $"treatment:{treatment.Id}", "medical_treatment_completed",
                treatment.HouseholdId, $"家庭 {treatment.HouseholdId} 完成药品治疗"));
        }

        var producedMedicine = new List<WorldEvent>();
        foreach (var region in snapshot.Society.Regions)
        {
            if (!stockMap.TryGetValue(region.Id, out var stock) ||
                !stock.TryGetValue("药草", out var herbs) || herbs <= 0) continue;
            var herbalSkill = snapshot.Society.People.Where(person => person.Active &&
                    person.RegionId == region.Id)
                .Sum(person => person.SkillRank(SocietySkill.Herbalism));
            var workshops = snapshot.BuildingItems.Count(building =>
                building.RegionId == region.Id && building.Type == BuildingType.Workshop &&
                building.Condition >= 30);
            var production = (int)Math.Min(herbs,
                Math.Min(1000L, (long)herbalSkill / 2 + workshops));
            if (production <= 0) continue;
            stock["药草"] = herbs - production;
            stock["药品"] = checked(stock.GetValueOrDefault("药品") + production);
            producedMedicine.Add(Event(context, $"medicine-production:{region.Id}", "medicine_produced",
                region.Id, $"地区 {region.Name} 消耗 {production} 份药草，生产药品"));
        }
        newEvents.AddRange(producedMedicine);

        var landValues = snapshot.LandItems.ToDictionary(parcel => parcel.Id, parcel =>
        {
            var index = regionChanges[parcel.RegionId].LandPriceIndex;
            return checked((long)parcel.Area * Math.Max(1, parcel.Quality) * index / 100);
        }, StringComparer.Ordinal);
        var inventoryDeltas = new Dictionary<(string AccountId, string CommodityId), long>();
        foreach (var key in snapshot.EconomicInventoryItems.Select(item => (item.AccountId, item.CommodityId))
            .Concat(inventories.Select(item => (item.AccountId, item.CommodityId))).Distinct())
        {
            var before = snapshot.EconomicInventoryItems.FirstOrDefault(item =>
                item.AccountId == key.AccountId && item.CommodityId == key.CommodityId)?.Quantity ?? 0;
            var after = inventories.FirstOrDefault(item =>
                item.AccountId == key.AccountId && item.CommodityId == key.CommodityId)?.Quantity ?? 0;
            if (after != before) inventoryDeltas[key] = after - before;
        }
        var changedProfiles = profiles.Values.ToArray();
        var changedUnions = unions.ToArray();
        var changedContracts = contracts.ToArray();
        var changedInheritance = inheritances.ToArray();
        var changedPeople = people.Values.ToArray();
        var changedHouseholds = households.Values.ToArray();
        var changedMarkets = markets.ToArray();
        var changedTreatments = treatments.Select(item => completedTreatments.Contains(item.Id)
            ? item with { Status = MedicalTreatmentStatus.Completed }
            : item).ToArray();
        var changedStocks = stockMap.Select(pair => new ResourceStock(pair.Key, pair.Value)).ToArray();
        var changedRegions = regionChanges.Values.ToArray();

        return new WorldTickProposal<IntegratedWorldState>(current =>
        {
            var profileMap = changedProfiles.ToDictionary(item => item.PersonId, StringComparer.Ordinal);
            var unionMap = changedUnions.ToDictionary(item => item.Id, StringComparer.Ordinal);
            var treatmentMap = treatmentUpdates;
            var regionMap = changedRegions.ToDictionary(item => item.Id, StringComparer.Ordinal);
            var householdMap = changedHouseholds.ToDictionary(item => item.Id, StringComparer.Ordinal);
            var currentPeople = current.Society.People.ToDictionary(item => item.Id, StringComparer.Ordinal);
            foreach (var changed in changedPeople)
                if (currentPeople.TryGetValue(changed.Id, out var existing))
                    currentPeople[changed.Id] = existing with
                    {
                        Active = changed.Active,
                        Energy = changed.Energy,
                        Role = changed.Role
                    };
                else currentPeople[changed.Id] = changed;
            var currentStocks = current.StockItems.ToDictionary(
                stock => stock.RegionId,
                stock => stock.Items.ToDictionary(item => item.Key, item => item.Value, StringComparer.Ordinal),
                StringComparer.Ordinal);
            foreach (var stock in changedStocks)
                if (currentStocks.TryGetValue(stock.RegionId, out var existing))
                    foreach (var item in stock.Items)
                    {
                        var before = snapshot.StockItems.FirstOrDefault(source =>
                            source.RegionId == stock.RegionId)?.Items.GetValueOrDefault(item.Key) ?? 0;
                        var delta = item.Value - before;
                        existing[item.Key] = Math.Max(0, checked(existing.GetValueOrDefault(item.Key) + delta));
                    }
                else currentStocks[stock.RegionId] = stock.Items.ToDictionary(
                    item => item.Key, item => item.Value, StringComparer.Ordinal);
            var currentRegions = current.Society.Regions.Select(region =>
            {
                if (!regionMap.TryGetValue(region.Id, out var change)) return region;
                return region with
                {
                    HousingDemand = change.HousingDemand,
                    HousingPrice = change.HousingPrice,
                    WageIndex = change.WageIndex,
                    LaborSupply = change.LaborSupply,
                    LaborDemand = change.LaborDemand,
                    MigrationInflow = change.MigrationInflow,
                    MigrationOutflow = change.MigrationOutflow,
                    LandDemand = change.LandDemand,
                    LandPriceIndex = change.LandPriceIndex,
                    Order = Math.Clamp(region.Order + change.Order -
                        snapshot.Society.Regions.Single(source => source.Id == region.Id).Order, 0, 100),
                    DemandBonus = Math.Max(0, checked(region.DemandBonus +
                        change.DemandBonus - snapshot.Society.Regions.Single(source => source.Id == region.Id).DemandBonus))
                };
            }).ToArray();
            return current with
            {
                Society = current.Society with
                {
                    People = currentPeople.Values.OrderBy(person => person.Id, StringComparer.Ordinal).ToArray(),
                    Households = current.Society.Households.Select(home =>
                    {
                        if (!householdMap.TryGetValue(home.Id, out var changed)) return home;
                        var baseline = snapshot.Society.Households.Single(source => source.Id == home.Id);
                        return home with
                        {
                            Population = checked(home.Population + changed.Population - baseline.Population),
                            AgeYears = checked(home.AgeYears + changed.AgeYears - baseline.AgeYears),
                            ChildCount = checked(home.ChildCount + changed.ChildCount - baseline.ChildCount),
                            AdultCount = checked(home.AdultCount + changed.AdultCount - baseline.AdultCount),
                            ElderCount = checked(home.ElderCount + changed.ElderCount - baseline.ElderCount),
                            OwnerId = changed.OwnerId != baseline.OwnerId ? changed.OwnerId : home.OwnerId
                        };
                    }).ToArray(),
                    Regions = currentRegions
                },
                PersonProfiles = current.PersonProfileItems
                    .Where(profile => !profileMap.ContainsKey(profile.PersonId))
                    .Concat(changedProfiles).ToArray(),
                FamilyUnions = current.FamilyUnionItems
                    .Where(union => !unionMap.ContainsKey(union.Id))
                    .Concat(changedUnions).ToArray(),
                InheritanceRecords = current.InheritanceRecordItems
                    .Concat(changedInheritance.Where(item => !current.InheritanceRecordItems.Any(old => old.Id == item.Id)))
                    .ToArray(),
                EmploymentContracts = current.EmploymentContractItems
                    .Where(contract => !changedContracts.Any(changed => changed.Id == contract.Id))
                    .Concat(changedContracts).ToArray(),
                LaborMarkets = changedMarkets,
                MedicalTreatments = changedTreatments,
                Health = current.HealthItems.Select(record =>
                    treatmentMap.TryGetValue(record.HouseholdId, out var updated)
                        ? record with
                        {
                            DiseaseBurden = Math.Max(0, record.DiseaseBurden -
                                (snapshot.HealthItems.FirstOrDefault(old => old.HouseholdId == record.HouseholdId)?.DiseaseBurden ?? record.DiseaseBurden) +
                                updated.DiseaseBurden),
                            Sanitation = Math.Min(100, record.Sanitation +
                                updated.Sanitation -
                                (snapshot.HealthItems.FirstOrDefault(old => old.HouseholdId == record.HouseholdId)?.Sanitation ?? updated.Sanitation)),
                            LastUpdatedDay = Math.Max(record.LastUpdatedDay, updated.LastUpdatedDay)
                        }
                        : record).ToArray(),
                Stocks = currentStocks.Select(pair => new ResourceStock(pair.Key, pair.Value)).ToArray(),
                Land = current.LandItems.Select(parcel =>
                    landValues.TryGetValue(parcel.Id, out var value)
                        ? parcel with
                        {
                            MarketValue = Math.Max(0, checked(parcel.MarketValue +
                                value - snapshot.LandItems.Single(source => source.Id == parcel.Id).MarketValue))
                        }
                        : parcel).ToArray(),
                EconomicInventories = ApplyInventoryDeltas(current.EconomicInventoryItems, inventoryDeltas),
                InheritedInventories = current.InheritedInventoryItems.Concat(
                    inheritedInventories.Where(item =>
                        !snapshot.InheritedInventoryItems.Any(old => old.Id == item.Id))).ToArray(),
                EconomicAccounts = current.EconomicAccountItems.Select(account =>
                {
                    var before = snapshot.EconomicAccountItems.FirstOrDefault(item => item.Id == account.Id);
                    var after = accounts.FirstOrDefault(item => item.Id == account.Id);
                    return before is null || after is null ? account :
                        account with { Balance = checked(account.Balance + after.Balance - before.Balance) };
                }).Concat(accounts.Where(account => !snapshot.EconomicAccountItems.Any(old => old.Id == account.Id)))
                    .ToArray(),
                EconomicLedger = current.EconomicLedgerItems.Concat(
                    ledger.Where(entry => !snapshot.EconomicLedgerItems.Any(old => old.Id == entry.Id))).ToArray(),
                Events = current.EventItems.Concat(newEvents.Select(item => new WorldEventRecord(
                    item.EventId, item.Day.Value, item.EventType, item.Payload, item.AggregateId))).ToArray()
            };
        }, newEvents.AsReadOnly());
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        Event(context, "settled", "society_dynamics_settled", "society",
            "人口档案、家庭关系、就业市场、医疗资源与迁徙反馈结算完成")
    ];

    private static IReadOnlyList<EconomicInventory> ApplyInventoryDeltas(
        IReadOnlyList<EconomicInventory> current,
        IReadOnlyDictionary<(string AccountId, string CommodityId), long> deltas)
    {
        var items = current.ToDictionary(item => (item.AccountId, item.CommodityId), item => item.Quantity);
        foreach (var delta in deltas)
        {
            var quantity = checked(items.GetValueOrDefault(delta.Key) + delta.Value);
            if (quantity < 0)
                throw new InvalidOperationException(
                    $"继承库存与当日市场交易冲突：{delta.Key.AccountId}/{delta.Key.CommodityId}");
            if (quantity == 0) items.Remove(delta.Key);
            else items[delta.Key] = quantity;
        }
        return items.Select(pair => new EconomicInventory(
            pair.Key.AccountId, pair.Key.CommodityId, pair.Value)).ToArray();
    }

    private static int ConvergenceStep(int current, int target, int maximumStep)
    {
        var difference = target - current;
        if (difference == 0) return 0;
        var magnitude = Math.Min(maximumStep, Math.Max(1, Math.Abs(difference) / 5));
        return Math.Sign(difference) * magnitude;
    }

    private static int BestSkill(Person person) =>
        EnumCompatibility.GetValues<SocietySkill>().Select(person.SkillRank).DefaultIfEmpty(0).Max();

    private static SocietySkill PrimarySkill(Person person)
    {
        var strongest = EnumCompatibility.GetValues<SocietySkill>()
            .Select(skill => (Skill: skill, Rank: person.SkillRank(skill)))
            .OrderByDescending(item => item.Rank)
            .ThenBy(item => item.Skill)
            .First();
        if (strongest.Rank > 0) return strongest.Skill;
        return person.Role switch
        {
            SocietyRole.Farmer => SocietySkill.Agriculture,
            SocietyRole.Merchant => SocietySkill.Commerce,
            SocietyRole.Carrier => SocietySkill.Logistics,
            SocietyRole.Official => SocietySkill.Governance,
            _ => SocietySkill.Agriculture
        };
    }

    private static SocietyRole RoleForSkill(SocietySkill skill) =>
        skill switch
        {
            SocietySkill.Agriculture => SocietyRole.Farmer,
            SocietySkill.Commerce or SocietySkill.Craftsmanship => SocietyRole.Merchant,
            SocietySkill.Logistics => SocietyRole.Carrier,
            SocietySkill.Governance or SocietySkill.PublicHealth => SocietyRole.Official,
            _ => SocietyRole.Official
        };

    private static PersonLifeProfile? FindHeir(
        PersonLifeProfile deceased,
        IReadOnlyDictionary<string, PersonLifeProfile> profiles,
        int day)
    {
        if (deceased.SpouseId is not null &&
            profiles.TryGetValue(deceased.SpouseId, out var spouse) &&
            spouse.DeathDay is null)
            return spouse;
        var children = profiles.Values.Where(profile =>
                profile.FatherId == deceased.PersonId || profile.MotherId == deceased.PersonId)
            .Where(profile => profile.DeathDay is null && ((long)day - profile.BirthDay) / 360L >= 18)
            .OrderBy(profile => profile.BirthDay).ThenBy(profile => profile.PersonId, StringComparer.Ordinal);
        return children.FirstOrDefault();
    }

    private static int StableRoll(string value, int seed, int day)
    {
        long hash = seed * 17L + day * 13L;
        foreach (var character in value) hash = (hash * 31 + character) % 1000003;
        return (int)(Math.Abs(hash) % 100);
    }

    private static int recentPopulation(
        IReadOnlyList<MigrationRecord> records, string regionId, int day, bool inflow) =>
        (int)Math.Clamp(records.Where(item => item.Day > day - 30 &&
            (inflow ? item.DestinationRegionId == regionId : item.OriginRegionId == regionId))
            .Sum(item => (long)item.Population), 0L, int.MaxValue);

    private static WorldEvent Event(
        WorldTickContext context, string suffix, string type, string aggregate, string summary) =>
        new($"tick:{context.TickId}:society:{suffix}", context.Day, type, aggregate, summary);
}
