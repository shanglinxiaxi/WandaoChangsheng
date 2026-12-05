using Wandao.Domain;

namespace Wandao.Infrastructure;

/// <summary>
/// Application boundary between a Unity client and the authoritative C# world kernel.
/// Unity scenes and views must consume this service rather than own persistent world state.
/// </summary>
public sealed class WorldSessionService
{
    private readonly JsonWorldSaveStore _saveStore;
    private readonly long _revisionBase;

    private WorldSessionService(
        IntegratedWorldState initialState,
        JsonWorldSaveStore saveStore,
        long revisionBase)
    {
        ArgumentNullException.ThrowIfNull(initialState);
        _saveStore = saveStore ?? throw new ArgumentNullException(nameof(saveStore));
        if (revisionBase < 0) throw new ArgumentOutOfRangeException(nameof(revisionBase));
        _revisionBase = revisionBase;
        Kernel = new IntegratedWorldKernel(initialState);
    }

    public IntegratedWorldKernel Kernel { get; }

    /// <summary>
    /// Monotonic revision across process restarts. The kernel's in-memory revision starts at zero
    /// after loading; this offset preserves the checkpoint chain's persisted revision sequence.
    /// </summary>
    public long PersistedRevision => checked(_revisionBase + Kernel.Revision);

    public static WorldSessionService StartNew(
        IntegratedWorldState initialState,
        JsonWorldSaveStore saveStore) =>
        new(initialState, saveStore, revisionBase: 0);

    public static async Task<WorldSessionService> LoadLatestAsync(
        JsonWorldSaveStore saveStore,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(saveStore);
        var archive = await saveStore.LoadLatestAsync(cancellationToken).ConfigureAwait(false);
        return new WorldSessionService(
            archive.State, saveStore, archive.Checkpoint.WorldRevision);
    }

    /// <summary>
    /// Advances exactly one in-game day through the atomic world kernel. A seven-day checkpoint
    /// is attempted only after the tick commits. A storage failure is reported separately because
    /// an already committed in-memory world tick cannot truthfully be rolled back by the UI.
    /// </summary>
    public async Task<WorldSessionTickResult> AdvanceOneDayAsync(
        string tickId,
        long expectedKernelRevision,
        WorldDay targetDay,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();
        var tick = Kernel.RunWorldTick(tickId, expectedKernelRevision, targetDay);
        if (!tick.Committed || !WorldSaveSchedule.IsCheckpointDay(targetDay))
            return new WorldSessionTickResult(tick, null, null);

        try
        {
            var checkpoint = await _saveStore.SaveIfDueAsync(
                tick.State, PersistedRevision, cancellationToken).ConfigureAwait(false);
            return new WorldSessionTickResult(tick, checkpoint, null);
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
        {
            throw;
        }
        catch (Exception exception)
        {
            return new WorldSessionTickResult(tick, null, exception.Message);
        }
    }

    /// <summary>
    /// Retries a failed seven-day checkpoint without advancing the world a second time.
    /// Calling this outside a checkpoint day is a no-op.
    /// </summary>
    public Task<WorldSaveCheckpoint?> RetryCheckpointAsync(
        CancellationToken cancellationToken = default)
    {
        var day = new WorldDay(Kernel.State.Society.Day);
        if (!WorldSaveSchedule.IsCheckpointDay(day))
            return Task.FromResult<WorldSaveCheckpoint?>(null);
        return _saveStore.SaveIfDueAsync(Kernel.State, PersistedRevision, cancellationToken);
    }
}

public sealed record WorldSessionTickResult(
    WorldKernelResult<IntegratedWorldState> Tick,
    WorldSaveCheckpoint? Checkpoint,
    string? CheckpointError)
{
    public bool CheckpointSucceeded => Checkpoint is not null;
}
