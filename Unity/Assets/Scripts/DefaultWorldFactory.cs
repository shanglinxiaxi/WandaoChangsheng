using System;
using Wandao.Domain;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>
    /// Minimal, deterministic first-world seed for the first playable Android build.
    /// It is called only when the persistent save directory contains no checkpoints.
    /// </summary>
    public sealed class DefaultWorldFactory : MonoBehaviour, IWorldFactory
    {
        public IntegratedWorldState CreateInitialWorld()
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
                new[]
                {
                    new WorldMapNode("node-river", "river", "河谷州", 20, 60),
                    new WorldMapNode("node-ridge", "ridge", "青岭州", 65, 35,
                        WorldTerrain.Hills, Elevation: 120)
                },
                new[]
                {
                    new WorldMapRoute("route-river-ridge", "river", "ridge",
                        Distance: 8, Terrain: WorldTerrain.Hills, RoadLevel: 2,
                        Danger: 5, Toll: 1)
                });

            var cultivation = new[]
            {
                new CultivationProfile("person-founder-001",
                    Constitution: 58, Comprehension: 54, Experience: 0,
                    Energy: 85, SpiritStones: 12,
                    Realm: CultivationRealm.Mortal, RealmProgress: 0,
                    RealmStage: 0, LastPracticeDay: 0,
                    AutoCultivation: true)
            };

            var state = new IntegratedWorldState(
                new SocietyState(1, people, households, regions,
                    Array.Empty<SocietyTask>(), Array.Empty<string>()),
                Map: map,
                CultivationProfiles: cultivation);

            var violations = state.ValidateInvariants();
            if (violations.Count > 0)
                throw new InvalidOperationException(
                    "初始世界数据未通过领域校验：" + string.Join("；", violations));

            return state;
        }
    }
}
