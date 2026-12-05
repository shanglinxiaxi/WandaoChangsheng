using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class PopulationAgricultureEconomyPhaseTests
{
    private static IntegratedWorldState State(
        int day = 89, int grain = 100, int population = 10, int farmland = 2,
        int warehouse = 100, int market = 10, int price = 10) => new(
        new SocietyState(day,
            [new Person("farmer-1", "农户", SocietyRole.Farmer, "river",
                HouseholdId: "home", Skill: 2,
                Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Agriculture] = 3 })],
            [new Household("home", "river", population, grain, farmland,
                ChildCount: 2, AdultCount: population - 2, ElderCount: 0,
                LandQuality: 80, CultivatedArea: farmland)],
            [new Region("river", "河谷", Warehouse: warehouse, Capacity: Math.Max(500, warehouse),
                Market: market, BasePrice: 10, Price: price, StorageProtection: 0)],
            [], [], WeatherSeed: 17),
        Land: [new LandParcel("field", "river", Math.Max(1, farmland), 80, "home")]);

    private sealed class NoOpPhase(string id, int order) : IWorldSnapshotTickPhase<IntegratedWorldState>
    {
        public string PhaseId => id;
        public int Order => order;
        public IReadOnlyList<string> DependsOn => order == 0 ? [] : [IntegratedWorldKernel.RequiredTickPhaseIds[order - 1]];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            Propose(candidate, context).Apply(candidate);
        public IWorldTickProposal<IntegratedWorldState> Propose(
            IntegratedWorldState snapshot, WorldTickContext context) =>
            new WorldTickProposal<IntegratedWorldState>(current => current);
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) => [];
    }

    [Fact]
    public void Population_phase_consumes_daily_rations_without_creating_grain()
    {
        var initial = State(grain: 100);
        var next = new PopulationDailyPhase().Execute(initial, new WorldTickContext("t", new WorldDay(90), 0));

        Assert.Equal(90, next.Society.Households.Single().Grain);
        Assert.Equal(10, next.Society.Households.Single().Population);
        Assert.Equal(100, initial.Society.Households.Single().Grain);
        Assert.Equal(10, initial.Society.Households.Single().ChildCount +
            initial.Society.Households.Single().AdultCount);
    }

    [Fact]
    public void Population_phase_models_famine_and_preserves_cohort_population_identity()
    {
        var initial = State(grain: 0, population: 10);
        var next = new PopulationDailyPhase().Execute(initial, new WorldTickContext("t", new WorldDay(90), 0));
        var home = next.Society.Households.Single();

        Assert.Equal(6, home.Population);
        Assert.Equal(1, home.ChildCount);
        Assert.Equal(5, home.AdultCount);
        Assert.Equal(home.Population, home.ChildCount + home.AdultCount + home.ElderCount);
        Assert.Equal(0, home.Grain);
    }

    [Fact]
    public void Agriculture_phase_produces_grain_only_at_season_boundary_and_from_farmer_households()
    {
        var initial = State(day: 89, grain: 0);
        var next = new AgricultureDailyPhase().Execute(initial, new WorldTickContext("t", new WorldDay(90), 0));

        Assert.True(next.Society.Households.Single().Grain > 0);
        Assert.Equal(0, initial.Society.Households.Single().Grain);
        var ordinaryDay = new AgricultureDailyPhase().Execute(initial,
            new WorldTickContext("t2", new WorldDay(91), 0));
        Assert.Equal(0, ordinaryDay.Society.Households.Single().Grain);
    }

    [Fact]
    public void Population_ration_and_agriculture_harvest_deltas_merge_without_overwriting_each_other()
    {
        var initial = State(day: 89, grain: 100);
        var context = new WorldTickContext("combined-grain-day", new WorldDay(90), 0);
        var populationProposal = new PopulationDailyPhase().Propose(initial, context);
        var agricultureProposal = new AgricultureDailyPhase().Propose(initial, context);

        var afterPopulation = populationProposal.Apply(initial);
        var afterAgriculture = agricultureProposal.Apply(afterPopulation);

        Assert.Equal(90, afterPopulation.Society.Households.Single().Grain);
        Assert.Equal(147, afterAgriculture.Society.Households.Single().Grain);
        Assert.Equal(100, initial.Society.Households.Single().Grain);
        Assert.Equal(90, afterAgriculture.Society.Households.Single().LastHarvestDay);
    }

    [Fact]
    public void Agriculture_phase_uses_registered_land_not_household_cached_area()
    {
        var initial = State(day: 89, grain: 0) with
        {
            Society = State(day: 89, grain: 0).Society with
            {
                Households = [new Household("home", "river", Population: 10,
                    Grain: 0, Farmland: 0, ChildCount: 2, AdultCount: 8,
                    HasLandRight: false, CultivatedArea: 0)]
            },
            Land = [new LandParcel("field", "river", 2, 80, "home")]
        };

        var next = new AgricultureDailyPhase().Execute(initial,
            new WorldTickContext("land-authority", new WorldDay(90), 0));

        Assert.True(next.Society.Households.Single().Grain > 0);
        Assert.Equal(0, initial.Society.Households.Single().Grain);
    }

    [Fact]
    public void Agriculture_phase_does_not_harvest_land_reserved_by_construction()
    {
        var initial = State(day: 89, grain: 0) with
        {
            Land = [new LandParcel("field", "river", 2, 80, "home",
                ReservedByProjectId: "project-1")]
        };

        var next = new AgricultureDailyPhase().Execute(initial,
            new WorldTickContext("reserved-land", new WorldDay(90), 0));

        Assert.Equal(0, next.Society.Households.Single().Grain);
    }

    [Fact]
    public void Economy_phase_applies_storage_loss_and_moves_price_toward_supply_demand_target()
    {
        var initial = State(day: 90, warehouse: 100, market: 0, price: 40);
        var next = new EconomyDailyPhase().Execute(initial, new WorldTickContext("t", new WorldDay(91), 0));
        var region = next.Society.Regions.Single();

        Assert.InRange(region.Warehouse, 97, 99);
        Assert.InRange(region.Price, 1, 39);
        Assert.Equal(100, initial.Society.Regions.Single().Warehouse);
        Assert.Equal(40, initial.Society.Regions.Single().Price);
    }

    [Fact]
    public void Population_agriculture_and_economy_remain_valid_over_360_atomic_ticks()
    {
        var phases = IntegratedWorldKernel.RequiredTickPhaseIds.Select((id, index) =>
            (IWorldTickPhase<IntegratedWorldState>)(id switch
            {
                "environment" => new EnvironmentDailyPhase(),
                "population" => new PopulationDailyPhase(),
                "agriculture" => new AgricultureDailyPhase(),
                "economy" => new EconomyDailyPhase(),
                "construction" => new ConstructionDailyPhase(),
                "governance" => new GovernanceDailyPhase(),
                "cultivation" => new CultivationDailyPhase(),
                "society" => new SocietyDynamicsDailyPhase(),
                "tasks" => new TaskDailyPhase(),
                "travel" => new WorldTravelDailyPhase(),
                _ => new NoOpPhase(id, index)
            })).ToArray();
        var initial = State(day: 89, grain: 1000, warehouse: 1000);
        var kernel = new IntegratedWorldKernel(initial, phases);

        for (var offset = 1; offset <= 360; offset++)
        {
            var result = kernel.RunWorldTick("long-run-" + offset, offset - 1,
                new WorldDay(89 + offset));
            Assert.True(result.Committed, result.RejectionReason);
            var state = kernel.State;
            var home = state.Society.Households.Single();
            var region = state.Society.Regions.Single();
            Assert.True(home.Grain >= 0);
            Assert.True(region.Warehouse >= 0);
            Assert.True(region.Market >= 0);
            Assert.Equal(home.Population,
                home.ChildCount + home.AdultCount + home.ElderCount);
        }

        Assert.Equal(449, kernel.State.Society.Day);
        Assert.Equal(361, kernel.State.Society.Version);
        Assert.Equal(360, kernel.Revision);
        Assert.Equal(31, kernel.State.Society.Households.Single().AgeYears);
    }

    [Fact]
    public void Integrated_tick_rolls_back_population_agriculture_and_economy_together()
    {
        var phases = IntegratedWorldKernel.RequiredTickPhaseIds.Select((id, index) =>
            (IWorldTickPhase<IntegratedWorldState>)(id switch
            {
                "population" => new PopulationDailyPhase(),
                "agriculture" => new AgricultureDailyPhase(),
                "economy" => new EconomyDailyPhase(),
                "society" => new SocietyDynamicsDailyPhase(),
                _ => new NoOpPhase(id, index)
            })).ToArray();
        var kernel = new IntegratedWorldKernel(State(), phases.Take(8).Append(
            new FailingPhase()).ToArray());
        var before = kernel.ReadSnapshot();

        var result = kernel.RunWorldTick("atomic-failure", 0, new WorldDay(90));

        Assert.False(result.Committed);
        Assert.Equal(before.State.Society.Day, kernel.State.Society.Day);
        Assert.Equal(before.State.Society.Households.Single().Grain, kernel.State.Society.Households.Single().Grain);
        Assert.Equal(before.State.Society.Regions.Single().Warehouse, kernel.State.Society.Regions.Single().Warehouse);
        Assert.Equal(before.Revision, kernel.Revision);
        Assert.Empty(kernel.EventLog);
    }

    private sealed class FailingPhase : IWorldSequentialTickPhase<IntegratedWorldState>
    {
        public string PhaseId => "tasks";
        public int Order => 8;
        public IReadOnlyList<string> DependsOn => ["society"];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            ExecuteWithEvents(candidate, context).State;
        public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
            IntegratedWorldState candidate, WorldTickContext context) =>
            throw new InvalidOperationException("deliberate phase failure");
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) => [];
    }
}
