using Wandao.Domain;
using Wandao.Infrastructure;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldSessionServiceTests
{
    [Fact]
    public async Task Unity_session_load_restores_latest_world_and_checkpoint_revision()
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
    public async Task New_unity_session_does_not_checkpoint_before_seventh_game_day()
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
}
