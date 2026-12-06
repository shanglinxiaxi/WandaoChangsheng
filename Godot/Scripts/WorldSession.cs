using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Wandao.Domain;
using Wandao.Infrastructure;

namespace Wandao.GodotClient;

/// <summary>
/// Thin Godot adapter. Session lifecycle and persistence policy belong to Infrastructure;
/// the client only forwards commands and exposes read-only world snapshots.
/// </summary>
public sealed class WorldSession
{
    private readonly WorldSessionService _service;

    private WorldSession(WorldSessionService service, string saveLocation)
    {
        _service = service;
        SaveLocation = saveLocation;
    }

    public IntegratedWorldKernel Kernel => _service.Kernel;
    public IntegratedWorldState State => _service.Kernel.ReadSnapshot().State;
    public string SaveLocation { get; }
    public string? LastSaveError { get; private set; }

    public static async Task<WorldSession> OpenAsync()
    {
        var saveRoot = Path.Combine(OS.GetUserDataDir(), "Wandao", "WorldSaves");
        var store = new JsonWorldSaveStore(saveRoot);
        var hasCheckpoints = Directory.Exists(saveRoot) &&
            Directory.EnumerateFiles(saveRoot, "checkpoint-*.json").Any();

        // A present but damaged checkpoint must fail visibly; never silently replace it
        // with a new world and thereby destroy the user's recovery path.
        var service = hasCheckpoints
            ? await WorldSessionService.LoadLatestAsync(store)
            : WorldSessionService.StartNew(WorldSeedFactory.CreateInitial(), store);

        return new WorldSession(service, saveRoot);
    }

    public async Task<WorldSessionTickResult> AdvanceOneDayAsync()
    {
        var snapshot = Kernel.ReadSnapshot();
        var nextDay = new WorldDay(checked(snapshot.State.Society.Day + 1));
        var result = await _service.AdvanceOneDayAsync(
            "godot-world-day:" + nextDay.Value,
            snapshot.Revision,
            nextDay);
        LastSaveError = result.CheckpointError;
        return result;
    }

    public WorldKernelResult<IntegratedWorldState> StartTravel(
        string travelId, string actorId, string originRegionId, string destinationRegionId)
    {
        var snapshot = Kernel.ReadSnapshot();
        return Kernel.StartTravel(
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
        var snapshot = Kernel.ReadSnapshot();
        return Kernel.InterruptTravel(
            "godot-travel-interrupt:" + travelId,
            snapshot.Revision,
            new WorldDay(snapshot.State.Society.Day),
            travelId,
            reason);
    }

    public WorldKernelResult<IntegratedWorldState> ResumeTravel(string travelId)
    {
        var snapshot = Kernel.ReadSnapshot();
        return Kernel.ResumeTravel(
            "godot-travel-resume:" + travelId,
            snapshot.Revision,
            new WorldDay(snapshot.State.Society.Day),
            travelId);
    }

    public async Task<bool> RetryCheckpointAsync()
    {
        try
        {
            var checkpoint = await _service.RetryCheckpointAsync();
            LastSaveError = null;
            return checkpoint is not null;
        }
        catch (Exception exception)
        {
            LastSaveError = exception.Message;
            return false;
        }
    }
}
