using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class SocietyDynamicsDailyPhaseTests
{
    [Fact]
    public void Daily_settlement_creates_individual_profiles_and_regional_labor_market_projection()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("farmer", "农夫", SocietyRole.Farmer, "river", "home",
                        Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Agriculture] = 8 })
                ],
                [new Household("home", "river", Population: 5, Grain: 50, AgeYears: 30)],
                [new Region("river", "河谷")], [], []),
            Land: [new LandParcel("field", "river", 4, 80, "home")]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("society-profiles", new WorldDay(7200), 0));

        var profile = Assert.Single(next.PersonProfileItems);
        Assert.Equal("farmer", profile.PersonId);
        Assert.Equal(-3600, profile.BirthDay);
        Assert.Equal(LifeStage.Adult, profile.Stage);
        var market = Assert.Single(next.LaborMarketItems);
        Assert.Equal(1, market.LaborSupply);
        Assert.Equal(1, market.Unemployment);
        Assert.Equal(8, next.Society.Regions.Single().LaborDemand);
        Assert.Equal(0, initial.PersonProfileItems.Count);
    }

    [Fact]
    public void Individual_life_stage_advances_from_child_to_adult_by_world_calendar()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(5759,
                [new Person("resident", "成长者", SocietyRole.Farmer, "river")],
                [], [new Region("river", "河谷")], [], []),
            PersonProfiles: [new PersonLifeProfile("resident", PersonSex.Unknown, BirthDay: 1)]);

        var child = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("life-stage-child", new WorldDay(5760), 0));
        Assert.Equal(LifeStage.Child, child.PersonProfileItems.Single().Stage);

        var adult = new SocietyDynamicsDailyPhase().Execute(child,
            new WorldTickContext("life-stage-adult", new WorldDay(6120), 0));
        Assert.Equal(LifeStage.Adult, adult.PersonProfileItems.Single().Stage);
    }

    [Fact]
    public void Adult_marriage_forms_a_family_union_and_updates_both_person_profiles()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("wife", "甲", SocietyRole.Farmer, "river", "home"),
                    new Person("husband", "乙", SocietyRole.Farmer, "river", "home")
                ],
                [new Household("home", "river", Population: 2, Grain: 100)],
                [new Region("river", "河谷")], [], []),
            PersonProfiles:
            [
                new PersonLifeProfile("wife", PersonSex.Female, BirthDay: 1, Fertility: 100),
                new PersonLifeProfile("husband", PersonSex.Male, BirthDay: 1, Fertility: 100)
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("marriage-day", new WorldDay(7200), 0));

        var union = Assert.Single(next.FamilyUnionItems);
        Assert.Contains(new[] { union.FirstPersonId, union.SecondPersonId }, id => id == "wife");
        Assert.Contains(new[] { union.FirstPersonId, union.SecondPersonId }, id => id == "husband");
        Assert.Equal("husband", next.PersonProfileItems.Single(item => item.PersonId == "wife").SpouseId);
        Assert.Equal("wife", next.PersonProfileItems.Single(item => item.PersonId == "husband").SpouseId);
    }

    [Fact]
    public void Married_adult_couple_can_have_a_child_and_household_cohorts_remain_conserved()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("mother", "母亲", SocietyRole.Farmer, "river", "home"),
                    new Person("father", "父亲", SocietyRole.Farmer, "river", "home")
                ],
                [new Household("home", "river", Population: 2, Grain: 100, AdultCount: 2)],
                [new Region("river", "河谷")], [], []),
            PersonProfiles:
            [
                new PersonLifeProfile("mother", PersonSex.Female, 1, SpouseId: "father", Fertility: 100),
                new PersonLifeProfile("father", PersonSex.Male, 1, SpouseId: "mother", Fertility: 100)
            ],
            FamilyUnions:
            [
                new FamilyUnion("union:mother:father:6840", "mother", "father", "home", 6840)
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("birth-day", new WorldDay(7200), 0));

        var child = Assert.Single(next.Society.People.Where(person => person.Id.StartsWith("person:birth:", StringComparison.Ordinal)));
        var profile = next.PersonProfileItems.Single(item => item.PersonId == child.Id);
        Assert.Equal("father", profile.FatherId);
        Assert.Equal("mother", profile.MotherId);
        var home = next.Society.Households.Single();
        Assert.Equal(3, home.Population);
        Assert.Equal(1, home.ChildCount);
        Assert.Equal(2, home.AdultCount);
        Assert.Equal(home.Population, home.ChildCount + home.AdultCount + home.ElderCount);
    }

    [Fact]
    public void Death_transfers_positive_cash_inheritance_to_adult_child_and_updates_population()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("parent", "长者", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "parent-cash"),
                    new Person("child", "继承人", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "child-cash")
                ],
                [new Household("home", "river", Population: 2, Grain: 50, AdultCount: 2)],
                [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("parent-cash", "parent", EconomicAccountKind.Household, "CNY", 40),
                new EconomicAccount("child-cash", "child", EconomicAccountKind.Household, "CNY", 10)
            ],
            PersonProfiles:
            [
                new PersonLifeProfile("parent", PersonSex.Male, BirthDay: 1, Health: 0),
                new PersonLifeProfile("child", PersonSex.Male, BirthDay: 1, FatherId: "parent")
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("inheritance-day", new WorldDay(7200), 0));

        Assert.False(next.Society.People.Single(person => person.Id == "parent").Active);
        Assert.Equal(0, next.EconomicAccountItems.Single(account => account.Id == "parent-cash").Balance);
        Assert.Equal(50, next.EconomicAccountItems.Single(account => account.Id == "child-cash").Balance);
        Assert.Equal(40, Assert.Single(next.InheritanceRecordItems).Amount);
        Assert.Equal(1, next.Society.Households.Single().Population);
        Assert.Contains("person_died", next.EventItems.Select(item => item.Type));
    }

    [Fact]
    public void Surviving_spouse_precedes_children_in_inheritance_and_union_is_dissolved()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("parent", "亡者", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "parent-cash"),
                    new Person("spouse", "配偶", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "spouse-cash"),
                    new Person("child", "成年子女", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "child-cash")
                ],
                [new Household("home", "river", Population: 3, Grain: 30)],
                [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("parent-cash", "parent", EconomicAccountKind.Household, "CNY", 50),
                new EconomicAccount("spouse-cash", "spouse", EconomicAccountKind.Household, "CNY", 0),
                new EconomicAccount("child-cash", "child", EconomicAccountKind.Household, "CNY", 0)
            ],
            PersonProfiles:
            [
                new PersonLifeProfile("parent", PersonSex.Male, 1, SpouseId: "spouse", Health: 0),
                new PersonLifeProfile("spouse", PersonSex.Female, 1, SpouseId: "parent"),
                new PersonLifeProfile("child", PersonSex.Unknown, 1, FatherId: "parent")
            ],
            FamilyUnions:
            [
                new FamilyUnion("union-parent-spouse", "parent", "spouse", "home", 6000)
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("spouse-inheritance", new WorldDay(7200), 0));

        Assert.Equal(50, next.EconomicAccountItems.Single(item => item.Id == "spouse-cash").Balance);
        Assert.Equal(0, next.EconomicAccountItems.Single(item => item.Id == "child-cash").Balance);
        var union = Assert.Single(next.FamilyUnionItems);
        Assert.Equal(FamilyUnionStatus.Dissolved, union.Status);
        Assert.Equal(7200, union.EndDay);
        Assert.Null(next.PersonProfileItems.Single(item => item.PersonId == "spouse").SpouseId);
        Assert.Null(next.PersonProfileItems.Single(item => item.PersonId == "parent").SpouseId);
    }

    [Fact]
    public void Medical_treatment_consumes_medicine_and_improves_household_health()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [], [new Household("home", "river")],
                [new Region("river", "河谷")], [], []),
            Stocks: [new ResourceStock("river", new Dictionary<string, int> { ["药品"] = 5 })],
            Health: [new HealthRecord("home", DiseaseBurden: 80, Sanitation: 30)],
            MedicalTreatments:
            [
                new MedicalTreatment("treat-1", "home", "river", "药品",
                    Quantity: 2, DiseaseRelief: 10, SanitationRelief: 3, ScheduledDay: 11)
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("medical-treatment", new WorldDay(11), 0));

        Assert.Equal(60, next.HealthItems.Single().DiseaseBurden);
        Assert.Equal(36, next.HealthItems.Single().Sanitation);
        Assert.Equal(3, next.StockItems.Single().Items["药品"]);
        Assert.Equal(MedicalTreatmentStatus.Completed, next.MedicalTreatmentItems.Single().Status);
        Assert.Contains("medical_treatment_completed", next.EventItems.Select(item => item.Type));
    }

    [Fact]
    public void Herbalism_and_workshops_convert_herbs_into_medicine_without_creating_input()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10,
                [new Person("herbalist", "药师", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Herbalism] = 6 })],
                [], [new Region("river", "河谷")], [], []),
            Buildings: [new Building("workshop", "river", BuildingType.Workshop)],
            Stocks: [new ResourceStock("river", new Dictionary<string, int> { ["药草"] = 10 })]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("medicine-production", new WorldDay(11), 0));
        var stock = next.StockItems.Single().Items;

        Assert.Equal(6, stock["药草"]);
        Assert.Equal(4, stock["药品"]);
        Assert.Equal(10, stock["药草"] + stock["药品"]);
    }

    [Fact]
    public void Medicine_production_on_one_day_funds_a_scheduled_treatment_on_the_next_day()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10,
                [new Person("herbalist", "药师", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Herbalism] = 6 })],
                [new Household("home", "river")],
                [new Region("river", "河谷")], [], []),
            Buildings: [new Building("workshop", "river", BuildingType.Workshop)],
            Stocks: [new ResourceStock("river", new Dictionary<string, int> { ["药草"] = 10 })],
            Health: [new HealthRecord("home", DiseaseBurden: 80, Sanitation: 30)],
            MedicalTreatments:
            [
                new MedicalTreatment("treat-next", "home", "river", "药品",
                    2, 10, 2, 12)
            ]);

        var phase = new SocietyDynamicsDailyPhase();
        var day11 = phase.Execute(initial,
            new WorldTickContext("medicine-day-11", new WorldDay(11), 0));
        Assert.Equal(4, day11.StockItems.Single().Items["药品"]);
        Assert.Equal(MedicalTreatmentStatus.Pending, day11.MedicalTreatmentItems.Single().Status);

        var day12 = phase.Execute(day11,
            new WorldTickContext("medicine-day-12", new WorldDay(12), 0));
        Assert.Equal(6, day12.StockItems.Single().Items["药品"]);
        Assert.Equal(60, day12.HealthItems.Single().DiseaseBurden);
        Assert.Equal(MedicalTreatmentStatus.Completed, day12.MedicalTreatmentItems.Single().Status);
    }

    [Fact]
    public void Migration_records_feed_housing_prices_wages_and_market_demand()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(100, [],
                [new Household("home", "coast")],
                [new Region("river", "河谷"), new Region("coast", "海滨")], [], []),
            MigrationRecords:
            [
                new MigrationRecord("move-1", "home", "river", "coast", 95, 5, 10, 3)
            ],
            Land: [new LandParcel("coast-field", "coast", 2, 80, "home")]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("migration-feedback", new WorldDay(101), 0));
        var coast = next.Society.Regions.Single(region => region.Id == "coast");

        Assert.Equal(5, coast.MigrationInflow);
        Assert.Equal(5, coast.DemandBonus);
        Assert.True(coast.HousingPrice > 100);
        Assert.True(coast.LandPriceIndex > 100);
        Assert.True(coast.Order < 60);
        Assert.True(coast.HousingDemand > 0);
        Assert.True(next.LandItems.Single().MarketValue > 0);
        Assert.Equal(5, next.LaborMarketItems.Single(item => item.RegionId == "coast").MigrationPressure);
    }

    [Fact]
    public void Labor_market_automatically_hires_eligible_unemployed_workers_and_pays_daily_wage()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [new Person("worker", "求职者", SocietyRole.Farmer, "river",
                    EconomicAccountId: "worker-cash")],
                [new Household("home", "river", Population: 5, AgeYears: 25)],
                [new Region("river", "河谷", TreasuryAccountId: "treasury")], [], []),
            Land: [new LandParcel("field", "river", 1, 80, "home")],
            EconomicAccounts:
            [
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
                new EconomicAccount("worker-cash", "worker", EconomicAccountKind.Household, "CNY", 0)
            ],
            PersonProfiles: [new PersonLifeProfile("worker", PersonSex.Male, 1)]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("auto-hire", new WorldDay(7200), 0));

        var contract = Assert.Single(next.EmploymentContractItems.Where(item => item.Active));
        Assert.Equal("worker", contract.PersonId);
        Assert.Equal(10, contract.DailyWage);
        Assert.Equal(90, next.EconomicAccountItems.Single(item => item.Id == "treasury").Balance);
        Assert.Equal(10, next.EconomicAccountItems.Single(item => item.Id == "worker-cash").Balance);
        Assert.Equal(EmploymentStatus.Employed,
            next.PersonProfileItems.Single(item => item.PersonId == "worker").Employment);
        Assert.Equal(1, next.LaborMarketItems.Single().Employed);
    }

    [Fact]
    public void Strongest_skill_can_change_occupation_when_a_matching_regional_vacancy_exists()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [new Person("artisan", "多能工", SocietyRole.Farmer, "river",
                    EconomicAccountId: "artisan-cash",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Commerce] = 9 })],
                [new Household("home", "river", Population: 5, AgeYears: 25)],
                [new Region("river", "河谷", TreasuryAccountId: "treasury")], [], []),
            Buildings: [new Building("workshop", "river", BuildingType.Workshop, Level: 1)],
            EconomicAccounts:
            [
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
                new EconomicAccount("artisan-cash", "artisan", EconomicAccountKind.Household, "CNY", 0)
            ],
            PersonProfiles: [new PersonLifeProfile("artisan", PersonSex.Male, 1)]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("occupation-change", new WorldDay(7200), 0));

        var contract = Assert.Single(next.EmploymentContractItems.Where(item => item.Active));
        Assert.Equal(SocietySkill.Commerce, contract.PrimarySkill);
        Assert.Equal(SocietyRole.Merchant,
            next.Society.People.Single(person => person.Id == "artisan").Role);
        Assert.Equal(1, next.LaborMarketItems.Single().MerchantVacancies);
        Assert.Equal(EmploymentStatus.Employed,
            next.PersonProfileItems.Single(profile => profile.PersonId == "artisan").Employment);
    }

    [Fact]
    public void Existing_employment_contract_pays_wages_and_updates_labor_market()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [new Person("worker", "工人", SocietyRole.Farmer, "river",
                    EconomicAccountId: "worker-cash")],
                [new Household("home", "river")],
                [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("employer", "工坊", EconomicAccountKind.Business, "CNY", 100),
                new EconomicAccount("worker-cash", "worker", EconomicAccountKind.Household, "CNY", 0)
            ],
            PersonProfiles: [new PersonLifeProfile("worker", PersonSex.Male, 1)],
            EmploymentContracts:
            [
                new EmploymentContract("job-1", "worker", "river", "employer", 5,
                    SocietySkill.Agriculture, 1)
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("payroll-day", new WorldDay(7200), 0));

        Assert.Equal(95, next.EconomicAccountItems.Single(account => account.Id == "employer").Balance);
        Assert.Equal(5, next.EconomicAccountItems.Single(account => account.Id == "worker-cash").Balance);
        Assert.Equal(1, next.LaborMarketItems.Single().Employed);
        Assert.Equal(0, next.LaborMarketItems.Single().Unemployment);
        Assert.Equal(1, next.EmploymentContractItems.Count(item => item.Active));
    }
}
