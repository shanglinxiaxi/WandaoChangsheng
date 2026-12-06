using Wandao.Domain;
using Wandao.Infrastructure;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldSessionServiceTests
{
    [Fact]
    public async Task Loaded_session_restores_latest_world_and_checkpoint_revision()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-session-test-" + Guid.NewGuid().ToString("N"));
        try
        {
            var store = new JsonWorldSaveStore(directory);
            var state = new IntegratedWorldState(
                new SocietyState(7, [], [], [new Region("river", "河谷")], [], []));
            var saved = await store.SaveIfDueAsync(state, 7);
            Assert.NotNull(saved);

            var session = await WorldSessionService.LoadLatestAsync(store);

            Assert.Equal(7, session.State.Society.Day);
            Assert.Equal(7, session.PersistedRevision);
            Assert.Equal(saved!.Id, (await session.RetryCheckpointAsync())!.Id);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public async Task New_session_does_not_checkpoint_before_seventh_game_day()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-session-test-" + Guid.NewGuid().ToString("N"));
        try
        {
            var store = new JsonWorldSaveStore(directory);
            var state = new IntegratedWorldState(
                new SocietyState(6, [], [], [new Region("river", "河谷")], [], []));
            var session = WorldSessionService.StartNew(state, store);

            Assert.Null(await session.RetryCheckpointAsync());
            Assert.False(Directory.Exists(directory) && Directory.GetFiles(directory).Length > 0);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public async Task Failed_checkpoint_blocks_all_world_writes_until_retry()
    {
        var store = new FailOnceWorldSaveStore();
        var session = WorldSessionService.StartNew(WorldSeedFactory.CreateInitial(), store);

        for (var day = 1; day < WorldSaveSchedule.IntervalDays - 1; day++)
        {
            var result = await session.AdvanceOneDayAsync();
            Assert.True(result.Tick.Committed, result.Tick.RejectionReason);
        }

        Assert.Equal(6, session.State.Society.Day);
        var failedCheckpoint = await session.AdvanceOneDayAsync();
        Assert.True(failedCheckpoint.Tick.Committed);
        Assert.Equal(7, session.State.Society.Day);
        Assert.NotNull(failedCheckpoint.CheckpointError);

        await Assert.ThrowsAsync<InvalidOperationException>(() => session.AdvanceOneDayAsync());
        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            session.StartTravelAsync("travel-while-checkpoint-pending",
                ["person-founder-001"], "river", "ridge"));

        var recovered = await session.RetryCheckpointAsync();
        Assert.NotNull(recovered);

        var travel = await session.StartTravelAsync(
            "travel-after-checkpoint-retry",
            ["person-founder-001"], "river", "ridge");
        Assert.True(travel.Committed, travel.RejectionReason);
    }

    private sealed class FailOnceWorldSaveStore : IWorldSaveStore
    {
        private int _attempts;

        public Task<WorldSaveCheckpoint?> SaveIfDueAsync(
            IntegratedWorldState state,
            long worldRevision,
            CancellationToken cancellationToken = default)
        {
            cancellationToken.ThrowIfCancellationRequested();
            if (Interlocked.Increment(ref _attempts) == 1)
                return Task.FromException<WorldSaveCheckpoint?>(
                    new IOException("模拟存档写入失败"));

            var checkpoint = WorldSaveCheckpointChain.CreateNext(
                new WorldDay(state.Society.Day),
                worldRevision,
                "test-hash-" + worldRevision,
                latest: null);
            return Task.FromResult<WorldSaveCheckpoint?>(checkpoint);
        }

        public Task<WorldSaveArchive> LoadLatestAsync(CancellationToken cancellationToken = default) =>
            Task.FromException<WorldSaveArchive>(
                new NotSupportedException("测试存储不支持读取"));
    }
}
