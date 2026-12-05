using Wandao.Domain;
using Xunit;
namespace Wandao.Domain.Tests;

public sealed class WorldTransactionCoordinatorTests
{
    private readonly WorldTransactionCoordinator _coordinator = new();
    private static WorldState State() => new(1, 0,
        new Dictionary<string, long> { ["grain"] = 10, ["treasury"] = 20 }, new HashSet<string>());

    [Fact]
    public void Commit_applies_all_deltas_and_records_one_version()
    {
        var result = _coordinator.Commit(State(), new("tx-1", "agriculture", 0,
            [new("grain", 5), new("treasury", -3)], [new("evt-1", "HarvestCompleted", "{}")]));
        Assert.True(result.Succeeded);
        Assert.Equal(15, result.State.Resources["grain"]);
        Assert.Equal(17, result.State.Resources["treasury"]);
        Assert.Equal(1, result.State.Version);
        Assert.Equal(2, result.Ledger.Count);
        Assert.Single(result.Events);
    }

    [Fact]
    public void Failure_rejects_entire_transaction_without_partial_mutation()
    {
        var before = State();
        var result = _coordinator.Commit(before, new("tx-2", "construction", 0,
            [new("grain", 100), new("treasury", -21)], []));
        Assert.False(result.Succeeded);
        Assert.Equal("insufficient_resource:treasury", result.Error);
        Assert.Same(before, result.State);
        Assert.Empty(result.Ledger);
        Assert.Equal(10, result.State.Resources["grain"]);
    }

    [Fact]
    public void Stale_snapshot_is_rejected()
    {
        var result = _coordinator.Commit(State(), new("tx-3", "market", 4, [new("grain", -1)], []));
        Assert.Equal("world_version_conflict", result.Error);
    }

    [Fact]
    public void Transaction_id_is_idempotent()
    {
        var first = _coordinator.Commit(State(), new("tx-4", "market", 0, [new("grain", -1)], []));
        var replay = _coordinator.Commit(first.State, new("tx-4", "market", 1, [new("grain", -1)], []));
        Assert.True(first.Succeeded);
        Assert.Equal("duplicate_transaction", replay.Error);
        Assert.Equal(9, replay.State.Resources["grain"]);
    }

    [Fact]
    public void Aggregated_deltas_cannot_overflow()
    {
        var before = new WorldState(1, 0, new Dictionary<string, long> { ["grain"] = long.MaxValue }, new HashSet<string>());
        var result = _coordinator.Commit(before, new("tx-5", "market", 0,
            [new("grain", long.MaxValue), new("grain", 1)], []));
        Assert.Equal("resource_delta_overflow", result.Error);
        Assert.Same(before, result.State);
    }
}
