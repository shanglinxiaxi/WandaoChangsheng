using Wandao.Domain;

namespace Wandao.Infrastructure;

/// <summary>
/// The single application write boundary between a game client, the authoritative world kernel,
/// and checkpoint persistence. All world writes are serialized here.
/// </summary>
public sealed class WorldSessionService
{
    private readonly IWorldSaveStore _saveStore;
    private readonly long _revisionBase;
    private readonly IntegratedWorldKernel _kernel;
    private readonly SemaphoreSlim _operationGate = new(1, 1);
    private bool _checkpointPending;

    private WorldSessionService(
        IntegratedWorldState initialState,
        IWorldSaveStore saveStore,
        long revisionBase)
    {
        ArgumentNullException.ThrowIfNull(initialState);
        _saveStore = saveStore ?? throw new ArgumentNullException(nameof(saveStore));
        if (revisionBase < 0) throw new ArgumentOutOfRangeException(nameof(revisionBase));
        _revisionBase = revisionBase;
        _kernel = new IntegratedWorldKernel(initialState);
    }

    public WorldKernelSnapshot<IntegratedWorldState> ReadSnapshot() => _kernel.ReadSnapshot();
    public IntegratedWorldState State => ReadSnapshot().State;
    public long Revision => _kernel.Revision;

    /// <summary>
    /// Monotonic revision across process restarts. The kernel's in-memory revision starts at zero
    /// after loading; this offset preserves the checkpoint chain's persisted revision sequence.
    /// </summary>
    public long PersistedRevision => checked(_revisionBase + _kernel.Revision);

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
    /// Advances exactly one in-game day through the atomic world kernel. The operation gate remains
    /// held through checkpoint persistence so no command can change the world between the tick
    /// snapshot and the saved revision. A failed checkpoint blocks every later write until retried.
    /// </summary>
    public async Task<WorldSessionTickResult> AdvanceOneDayAsync(
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();

            var snapshot = _kernel.ReadSnapshot();
            var targetDay = new WorldDay(checked(snapshot.State.Society.Day + 1));
            var tick = await Task.Run(
                () => _kernel.RunWorldTick(
                    "world-day:" + targetDay.Value,
                    snapshot.Revision,
                    targetDay),
                cancellationToken).ConfigureAwait(false);

            if (!tick.Committed || !WorldSaveSchedule.IsCheckpointDay(targetDay))
                return new WorldSessionTickResult(tick, null, null);

            try
            {
                var persistedRevision = checked(_revisionBase + tick.Revision);
                var checkpoint = await _saveStore.SaveIfDueAsync(
                    tick.State, persistedRevision, cancellationToken).ConfigureAwait(false);
                if (checkpoint is null)
                {
                    _checkpointPending = true;
                    return new WorldSessionTickResult(
                        tick, null, "七日检查点未写入，必须先重试存档才能继续世界运行");
                }

                return new WorldSessionTickResult(tick, checkpoint, null);
            }
            catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested)
            {
                _checkpointPending = true;
                return new WorldSessionTickResult(
                    tick, null, "七日检查点写入被取消，必须先重试存档才能继续世界运行");
            }
            catch (Exception exception)
            {
                _checkpointPending = true;
                return new WorldSessionTickResult(tick, null, exception.Message);
            }
        }
        finally
        {
            _operationGate.Release();
        }
    }

    public async Task<WorldKernelResult<IntegratedWorldState>> StartTravelAsync(
        string travelId,
        IReadOnlyList<string> actorIds,
        string originRegionId,
        string destinationRegionId,
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.StartTravel(
                "world.travel.start:" + travelId,
                snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day),
                travelId,
                actorIds,
                originRegionId,
                destinationRegionId);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    public async Task<WorldKernelResult<IntegratedWorldState>> InterruptTravelAsync(
        string travelId,
        string reason,
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.InterruptTravel(
                "world.travel.interrupt:" + travelId,
                snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day),
                travelId,
                reason);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    public async Task<WorldKernelResult<IntegratedWorldState>> ResumeTravelAsync(
        string travelId,
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.ResumeTravel(
                "world.travel.resume:" + travelId,
                snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day),
                travelId);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    public async Task<WorldKernelResult<IntegratedWorldState>> AttemptBreakthroughAsync(
        string personId,
        int roll,
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();
            var snapshot = _kernel.ReadSnapshot();
            var day = new WorldDay(snapshot.State.Society.Day);
            return _kernel.AttemptBreakthrough(
                $"world.cultivation.breakthrough:{personId}:{day.Value}",
                snapshot.Revision,
                day,
                personId,
                roll);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    public async Task<WorldKernelResult<IntegratedWorldState>> SetAutoCultivationAsync(
        string personId,
        bool enabled,
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            EnsureWritable();
            var snapshot = _kernel.ReadSnapshot();
            var day = new WorldDay(snapshot.State.Society.Day);
            var transactionId = $"world.cultivation.auto:{personId}:{day.Value}:{enabled}:{snapshot.Revision}";
            return _kernel.SetAutoCultivation(
                transactionId, snapshot.Revision, day, personId, enabled);
        }
        finally
        {
            _operationGate.Release();
        }
    }

    /// <summary>
    /// Retries a failed seven-day checkpoint without advancing the world a second time.
    /// The same operation gate prevents commands from racing with the retry.
    /// </summary>
    public async Task<WorldSaveCheckpoint?> RetryCheckpointAsync(
        CancellationToken cancellationToken = default)
    {
        await _operationGate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            var snapshot = _kernel.ReadSnapshot();
            var day = new WorldDay(snapshot.State.Society.Day);
            if (!WorldSaveSchedule.IsCheckpointDay(day))
                return null;

            var checkpoint = await _saveStore.SaveIfDueAsync(
                snapshot.State,
                checked(_revisionBase + snapshot.Revision),
                cancellationToken).ConfigureAwait(false);
            if (checkpoint is not null)
                _checkpointPending = false;
            return checkpoint;
        }
        finally
        {
            _operationGate.Release();
        }
    }

    private void EnsureWritable()
    {
        if (_checkpointPending)
            throw new InvalidOperationException(
                "上一七日检查点尚未保存成功。请先重试存档；在检查点恢复前禁止推进时间或修改世界。");
    }
}

public sealed record WorldSessionTickResult(
    WorldKernelResult<IntegratedWorldState> Tick,
    WorldSaveCheckpoint? Checkpoint,
    string? CheckpointError)
{
    public bool CheckpointSucceeded => Checkpoint is not null;
}
