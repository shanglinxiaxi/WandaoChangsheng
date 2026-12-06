using System;
using System.IO;
using System.Linq;
using Godot;
using Wandao.Domain;
using Wandao.Infrastructure;

namespace Wandao.GodotClient;

/// <summary>
/// Godot composition root for the authoritative, engine-independent world kernel.
/// Local persistence is provided by the platform-neutral infrastructure layer.
/// </summary>
public sealed class WorldSession
{
    private readonly JsonWorldSaveStore _store;
    private readonly IntegratedWorldKernel _kernel;
    private long _revisionBase;

    public IntegratedWorldKernel Kernel => _kernel;
    public IntegratedWorldState State => _kernel.ReadSnapshot().State;

    public WorldSession()
    {
        var saveRoot = Path.Combine(OS.GetUserDataDir(), "Wandao", "WorldSaves");
        _store = new JsonWorldSaveStore(saveRoot);

        IntegratedWorldState initialState;
        var hasCheckpoints = Directory.Exists(saveRoot) &&
            Directory.GetFiles(saveRoot, "checkpoint-*.json").Length > 0;
        if (hasCheckpoints)
        {
            var archive = _store.LoadLatestAsync().GetAwaiter().GetResult();
            initialState = archive.State;
            _revisionBase = archive.Checkpoint.WorldRevision;
        }
        else
        {
            initialState = CreateInitialWorld();
            _revisionBase = 0;
        }

        _kernel = new IntegratedWorldKernel(initialState);
    }

    public WorldKernelResult<IntegratedWorldState> AdvanceOneDay()
    {
        var snapshot = _kernel.ReadSnapshot();
        var nextDay = new WorldDay(snapshot.State.Society.Day + 1);
        var result = _kernel.RunWorldTick(
            "godot-world-day:" + nextDay.Value,
            snapshot.Revision,
            nextDay);

        if (result.Committed && WorldSaveSchedule.IsCheckpointDay(nextDay))
        {
            // The tick is committed before persistence. A failed checkpoint is retried
            // independently and must never replay an already committed world day.
            try
            {
                _store.SaveIfDueAsync(result.State, _revisionBase + snapshot.Revision + 1)
                    .GetAwaiter().GetResult();
                LastSaveError = null;
            }
            catch (Exception exception)
            {
                LastSaveError = exception.Message;
            }
        }

        return result;
    }

    public WorldKernelResult<IntegratedWorldState> StartTravel(
        string travelId, string actorId, string originRegionId, string destinationRegionId)
    {
        var snapshot = _kernel.ReadSnapshot();
        return _kernel.StartTravel(
            "godot-travel-start:" + travelId,
            snapshot.Revision,
            new WorldDay(snapshot.State.Society.Day),
            travelId,
            [actorId],
            originRegionId,
            destinationRegionId);
    }

    public WorldKernelResult<IntegratedWorldState> InterruptTravel(string travelId, string reason)
    {
        var snapshot = _kernel.ReadSnapshot();
        return _kernel.InterruptTravel(
            "godot-travel-interrupt:" + travelId,
            snapshot.Revision,
            new WorldDay(snapshot.State.Society.Day),
            travelId,
            reason);
    }

    public WorldKernelResult<IntegratedWorldState> ResumeTravel(string travelId)
    {
        var snapshot = _kernel.ReadSnapshot();
        return _kernel.ResumeTravel(
            "godot-travel-resume:" + travelId,
            snapshot.Revision,
            new WorldDay(snapshot.State.Society.Day),
            travelId);
    }

    public string? LastSaveError { get; private set; }

    public bool RetryCheckpoint()
    {
        var day = new WorldDay(State.Society.Day);
        if (!WorldSaveSchedule.IsCheckpointDay(day)) return false;
        try
        {
            var checkpoint = _store.SaveIfDueAsync(State, _revisionBase + _kernel.Revision)
                .GetAwaiter().GetResult();
            LastSaveError = null;
            return checkpoint is not null;
        }
        catch (Exception exception)
        {
            LastSaveError = exception.Message;
            return false;
        }
    }

    public string SaveLocation => Path.Combine(OS.GetUserDataDir(), "Wandao", "WorldSaves");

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

        var state = new IntegratedWorldState(
            new SocietyState(1, people, households, regions, [], []),
            Map: map,
            CultivationProfiles: cultivation);

        var violations = state.ValidateInvariants();
        if (violations.Count > 0)
            throw new InvalidOperationException(
                "初始世界数据未通过领域校验：" + string.Join("；", violations));

        return state;
    }
}
