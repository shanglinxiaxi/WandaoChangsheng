using Wandao.Domain;
using Wandao.Infrastructure;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldSessionServiceTests
{
    [Fact]
    public async Task Godot_session_load_restores_latest_world_and_checkpoint_revision()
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

            Assert.Equal(7, session.Kernel.State.Society.Day);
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
    public async Task Failed_day_seven_checkpoint_is_retried_before_day_eight_advances()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-session-test-" + Guid.NewGuid().ToString("N"));
        try
        {
            var innerStore = new JsonWorldSaveStore(directory);
            var flakyStore = new FailFirstSaveStore(innerStore);
            var state = new IntegratedWorldState(
                new SocietyState(6, [], [], [new Region("river", "河谷")], [], []));
            var session = WorldSessionService.StartNew(state, flakyStore);

            var daySeven = await session.AdvanceOneDayAsync("world-day-7", 0, new WorldDay(7));

            Assert.True(daySeven.Tick.Committed, daySeven.Tick.RejectionReason);
            Assert.NotNull(daySeven.CheckpointError);
            Assert.True(session.HasPendingCheckpoint);
            Assert.Equal(7, session.Kernel.State.Society.Day);

            var dayEight = await session.AdvanceOneDayAsync(
                "world-day-8", session.Kernel.Revision, new WorldDay(8));

            Assert.True(dayEight.Tick.Committed, dayEight.Tick.RejectionReason);
            Assert.False(session.HasPendingCheckpoint);
            Assert.Equal(8, session.Kernel.State.Society.Day);

            var recovered = await innerStore.LoadLatestAsync();
            Assert.Equal(7, recovered.State.Society.Day);
            Assert.Equal(1, flakyStore.SaveAttempts);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    private sealed class FailFirstSaveStore(IWorldSaveStore inner) : IWorldSaveStore
    {
        private bool _fail = true;
        public int SaveAttempts { get; private set; }

        public Task<WorldSaveCheckpoint?> SaveIfDueAsync(
            IntegratedWorldState state,
            long worldRevision,
            CancellationToken cancellationToken = default)
        {
            if (_fail)
            {
                _fail = false;
                SaveAttempts++;
                throw new IOException("模拟首次检查点写入失败");
            }

            return inner.SaveIfDueAsync(state, worldRevision, cancellationToken);
        }

        public Task<WorldSaveArchive> LoadLatestAsync(CancellationToken cancellationToken = default) =>
            inner.LoadLatestAsync(cancellationToken);
    }
}
