using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Wandao.Domain;
using Wandao.Infrastructure;

namespace Wandao.GodotClient;

/// <summary>
/// Thin Godot adapter. It exposes read-only world data and forwards all writes to the
/// serialized application service; the scene layer never owns the world kernel.
/// </summary>
public sealed class WorldSession
{
    private readonly WorldSessionService _service;

    private WorldSession(WorldSessionService service, string saveLocation)
    {
        _service = service;
        SaveLocation = saveLocation;
    }

    public WorldKernelSnapshot<IntegratedWorldState> ReadSnapshot() => _service.ReadSnapshot();
    public IntegratedWorldState State => ReadSnapshot().State;
    public long Revision => _service.Revision;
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
        var result = await _service.AdvanceOneDayAsync();
        LastSaveError = result.CheckpointError;
        return result;
    }

    public Task<WorldKernelResult<IntegratedWorldState>> StartTravelAsync(
        string travelId, IReadOnlyList<string> actorIds,
        string originRegionId, string destinationRegionId) =>
        _service.StartTravelAsync(travelId, actorIds, originRegionId, destinationRegionId);

    public Task<WorldKernelResult<IntegratedWorldState>> InterruptTravelAsync(
        string travelId, string reason) =>
        _service.InterruptTravelAsync(travelId, reason);

    public Task<WorldKernelResult<IntegratedWorldState>> ResumeTravelAsync(string travelId) =>
        _service.ResumeTravelAsync(travelId);

    public Task<WorldKernelResult<IntegratedWorldState>> AttemptBreakthroughAsync(string personId, int roll) =>
        _service.AttemptBreakthroughAsync(personId, roll);

    public Task<WorldKernelResult<IntegratedWorldState>> SetAutoCultivationAsync(
        string personId, bool enabled) =>
        _service.SetAutoCultivationAsync(personId, enabled);

    public async Task<bool> RetryCheckpointAsync()
    {
        try
        {
            var checkpoint = await _service.RetryCheckpointAsync();
            if (checkpoint is not null)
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
