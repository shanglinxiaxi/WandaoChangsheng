using Wandao.Domain;

namespace Wandao.Infrastructure;

/// <summary>
/// Application boundary between a game client and the authoritative C# world kernel.
/// Godot scenes and views must consume this service rather than own persistent world state.
/// </summary>
public sealed class WorldSessionService
{
    private readonly IWorldSaveStore _saveStore;
    private readonly long _revisionBase;
    private IntegratedWorldState? _pendingCheckpointState;
    private long _pendingCheckpointRevision;

    private WorldSessionService(
        IntegratedWorldState initialState,
        IWorldSaveStore saveStore,
        long revisionBase)
    {
        ArgumentNullException.ThrowIfNull(initialState);
        _saveStore = saveStore ?? throw new ArgumentNullException(nameof(saveStore));
        if (revisionBase < 0) throw new ArgumentOutOfRangeException(nameof(revisionBase));
        _revisionBase = revisionBase;
        Kernel = new IntegratedWorldKernel(initialState);
    }

    public IntegratedWorldKernel Kernel { get; }
    public bool HasPendingCheckpoint => _pendingCheckpointState is not null;

    /// <summary>
    /// Monotonic revision across process restarts. The kernel's in-memory revision starts at zero
    /// after loading; this offset preserves the checkpoint chain's persisted revision sequence.
    /// </summary>
    public long PersistedRevision => checked(_revisionBase + Kernel.Revision);

    public static WorldSessionService StartNew(
        IntegratedWorldState initialState,
        IWorldSaveStore saveStore) =>
        new(initialState, saveStore, revisionBase: 0);

    public static async Task<WorldSessionService> LoadLatestAsync(
        IWorldSaveStore saveStore,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(saveStore);
        var archive = await saveStore.LoadLatestAsync(cancellationToken).ConfigureAwait(false);
        return new WorldSessionService(
            archive.State, saveStore, archive.Checkpoint.WorldRevision);
    }

    /// <summary>
    /// Advances exactly one in-game day through the atomic world kernel. A seven-day checkpoint
    /// is attempted only after the tick commits. A storage failure is retained as an immutable
    /// pending snapshot and must be persisted before a later world day can advance.
    /// </summary>
    public async Task<WorldSessionTickResult> AdvanceOneDayAsync(
        string tickId,
        long expectedKernelRevision,
        WorldDay targetDay,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        // Never let the live world move beyond a failed checkpoint until that exact snapshot
        // is safely stored. Retrying this write cannot execute the already-committed world tick.
        if (_pendingCheckpointState is not null)
        {
            try
            {
                await PersistPendingCheckpointAsync(cancellationToken).ConfigureAwait(false);
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                throw new InvalidOperationException(
                    "上一检查点尚未保存成功，已阻止推进下一世界日。请先重试存档。", exception);
            }
        }

        var tick = Kernel.RunWorldTick(tickId, expectedKernelRevision, targetDay);
        if (!tick.Committed || !WorldSaveSchedule.IsCheckpointDay(targetDay))
            return new WorldSessionTickResult(tick, null, null);

        _pendingCheckpointState = tick.State;
        _pendingCheckpointRevision = PersistedRevision;

        try
        {
            var checkpoint = await PersistPendingCheckpointAsync(cancellationToken).ConfigureAwait(false);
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
    /// Retries the exact failed checkpoint snapshot, even if the live world has since been
    /// restored or otherwise moved. The caller must never re-run the corresponding world tick.
    /// </summary>
    public async Task<WorldSaveCheckpoint?> RetryCheckpointAsync(
        CancellationToken cancellationToken = default)
    {
        if (_pendingCheckpointState is not null)
            return await PersistPendingCheckpointAsync(cancellationToken).ConfigureAwait(false);

        var state = Kernel.State;
        var day = new WorldDay(state.Society.Day);
        if (!WorldSaveSchedule.IsCheckpointDay(day))
            return null;

        return await _saveStore.SaveIfDueAsync(
            state, PersistedRevision, cancellationToken).ConfigureAwait(false);
    }

    private async Task<WorldSaveCheckpoint?> PersistPendingCheckpointAsync(
        CancellationToken cancellationToken)
    {
        var state = _pendingCheckpointState
            ?? throw new InvalidOperationException("没有待重试的世界检查点");
        var revision = _pendingCheckpointRevision;

        var checkpoint = await _saveStore.SaveIfDueAsync(
            state, revision, cancellationToken).ConfigureAwait(false);

        if (checkpoint is null)
            throw new InvalidOperationException("存档服务未生成预期的七日检查点");

        // Clear only after the persistence layer confirms success.
        _pendingCheckpointState = null;
        _pendingCheckpointRevision = 0;
        return checkpoint;
    }
}

public sealed record WorldSessionTickResult(
    WorldKernelResult<IntegratedWorldState> Tick,
    WorldSaveCheckpoint? Checkpoint,
    string? CheckpointError)
{
    public bool CheckpointSucceeded => Checkpoint is not null;
}
