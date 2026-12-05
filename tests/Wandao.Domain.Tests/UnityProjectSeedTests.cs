using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class UnityProjectSeedTests
{
    [Fact]
    public void First_launch_world_seed_passes_invariants_and_one_full_world_day()
    {
        var state = CreateInitialWorld();
        Assert.Empty(state.ValidateInvariants());

        var kernel = new IntegratedWorldKernel(state);
        var result = kernel.RunWorldTick("unity-seed-smoke-day-2", 0, new WorldDay(2));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(2, result.State.Society.Day);
        Assert.Equal("person-founder-001", Assert.Single(result.State.Society.People).Id);
        Assert.Empty(result.State.ValidateInvariants());
    }

    private static IntegratedWorldState CreateInitialWorld()
    {
        var people = new[]
        {
            new Person("person-founder-001", "沈长生", SocietyRole.Farmer,
                "river", "family-001", Skill: 5, Energy: 85, Experience: 0, Level: 1)
        };
        var households = new[]
        {
            new Household("family-001", "river", Population: 1, Grain: 120,
                Farmland: 2, TaxRate: 5, AgeYears: 24,
                ChildCount: 0, AdultCount: 1, ElderCount: 0,
                LandQuality: 65, CultivatedArea: 2, HasLandRight: true)
        };
        var regions = new[]
        {
            new Region("river", "河谷州", Warehouse: 120, Capacity: 240,
                Market: 20, FieldGrain: 40, BasePrice: 10, Price: 10,
                TransportCost: 2, Treasury: 500),
            new Region("ridge", "青岭州", Warehouse: 90, Capacity: 200,
                Market: 15, FieldGrain: 25, BasePrice: 12, Price: 12,
                TransportCost: 3, Treasury: 350)
        };
        var map = new WorldMapState(100, 100,
            [
                new WorldMapNode("node-river", "river", "河谷州", 20, 60),
                new WorldMapNode("node-ridge", "ridge", "青岭州", 65, 35,
                    WorldTerrain.Hills, Elevation: 120)
            ],
            [
                new WorldMapRoute("route-river-ridge", "river", "ridge",
                    Distance: 8, Terrain: WorldTerrain.Hills, RoadLevel: 2,
                    Danger: 5, Toll: 1)
            ]);
        var cultivation = new[]
        {
            new CultivationProfile("person-founder-001",
                Constitution: 58, Comprehension: 54, Experience: 0,
                Energy: 85, SpiritStones: 12,
                Realm: CultivationRealm.Mortal, RealmProgress: 0,
                RealmStage: 0, LastPracticeDay: 0,
                AutoCultivation: true)
        };
        return new IntegratedWorldState(
            new SocietyState(1, people, households, regions, [], []),
            Map: map,
            CultivationProfiles: cultivation);
    }
}
