using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldKernelTests
{
    private sealed record TestState(int Balance, IReadOnlyList<string> Trace) : IWorldState<TestState>
    {
        public TestState DeepClone() => this with { Trace = Trace.ToArray() };
        public IReadOnlyList<string> ValidateInvariants() => Balance < 0 ? ["余额不能为负数"] : [];
    }

    private sealed class Phase(
        string id, int order, IReadOnlyList<string> dependencies,
        int delta = 0, bool fail = false) : IWorldTickPhase<TestState>
    {
        public string PhaseId => id;
        public int Order => order;
        public IReadOnlyList<string> DependsOn => dependencies;

        public TestState Execute(TestState candidate, WorldTickContext context)
        {
            if (fail) throw new InvalidOperationException("模拟阶段故障");
            return candidate with
            {
                Balance = candidate.Balance + delta,
                Trace = candidate.Trace.Append(id).ToArray()
            };
        }

        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent($"event:{context.TickId}:{id}", context.Day, "phase_completed", id, id)
        ];
    }

    [Fact]
    public void Snapshot_commit_is_versioned_and_rejects_stale_writer()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());

        var committed = kernel.CommitSnapshot("tx-1", 0, new WorldDay(1),
            state => (state with { Balance = 15 }, (IReadOnlyList<WorldEvent>)[]));
        var stale = kernel.CommitSnapshot("tx-2", 0, new WorldDay(1),
            state => (state with { Balance = 99 }, (IReadOnlyList<WorldEvent>)[]));

        Assert.True(committed.Committed);
        Assert.False(stale.Committed);
        Assert.Equal("world_revision_conflict", stale.RejectionReason);
        Assert.Equal(15, kernel.State.Balance);
        Assert.Equal(1, kernel.Revision);
    }

    [Fact]
    public void World_tick_sorts_dependencies_and_commits_once()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());
        var phases = new IWorldTickPhase<TestState>[]
        {
            new Phase("population", 20, ["environment"], 2),
            new Phase("environment", 10, [], 1),
            new Phase("agriculture", 30, ["population"], 3)
        };

        var result = kernel.RunWorldTick(new WorldTickContext("tick-1", new WorldDay(2), 0), phases);

        Assert.True(result.Committed);
        Assert.Equal(["environment", "population", "agriculture"], result.State.Trace);
        Assert.Equal(16, result.State.Balance);
        Assert.Equal(1, result.Revision);
        Assert.Equal(3, kernel.EventLog.Count);
    }

    [Fact]
    public void Failed_world_tick_rolls_back_all_phases_events_and_receipts()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());
        var phases = new IWorldTickPhase<TestState>[]
        {
            new Phase("first", 1, [], 5),
            new Phase("second", 2, ["first"], fail: true)
        };

        var failed = kernel.RunWorldTick(new WorldTickContext("tick-fail", new WorldDay(2), 0), phases);

        Assert.False(failed.Committed);
        Assert.Equal(10, failed.State.Balance);
        Assert.Equal(10, kernel.State.Balance);
        Assert.Empty(kernel.State.Trace);
        Assert.Empty(kernel.EventLog);
        Assert.Equal(0, kernel.Revision);

        var retry = kernel.RunWorldTick(new WorldTickContext("tick-fail", new WorldDay(2), 0),
            [new Phase("first", 1, [], 1)]);
        Assert.True(retry.Committed);
        Assert.Equal(11, kernel.State.Balance);
        Assert.Single(kernel.EventLog);
    }

    [Fact]
    public void World_tick_rejects_dependency_cycles_and_unknown_dependencies()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());

        var cycle = kernel.RunWorldTick(new WorldTickContext("cycle", new WorldDay(2), 0),
        [
            new Phase("a", 1, ["b"]),
            new Phase("b", 2, ["a"])
        ]);
        var missing = kernel.RunWorldTick(new WorldTickContext("missing", new WorldDay(2), 0),
        [
            new Phase("a", 1, ["not-registered"])
        ]);

        Assert.False(cycle.Committed);
        Assert.Contains("world_tick_phase_graph_invalid", cycle.RejectionReason);
        Assert.False(missing.Committed);
        Assert.Contains("world_tick_phase_graph_invalid", missing.RejectionReason);
        Assert.Equal(0, kernel.Revision);
    }

    [Fact]
    public async Task Concurrent_writers_cannot_commit_the_same_revision_twice()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());
        var first = Task.Run(() => kernel.CommitSnapshot("parallel-a", 0, new WorldDay(1),
            state => (state with { Balance = state.Balance + 1 }, (IReadOnlyList<WorldEvent>)[])));
        var second = Task.Run(() => kernel.CommitSnapshot("parallel-b", 0, new WorldDay(1),
            state => (state with { Balance = state.Balance + 1 }, (IReadOnlyList<WorldEvent>)[])));

        var results = await Task.WhenAll(first, second);

        Assert.Single(results, x => x.Committed);
        Assert.Single(results, x => !x.Committed && x.RejectionReason == "world_revision_conflict");
        Assert.Equal(11, kernel.State.Balance);
        Assert.Equal(1, kernel.Revision);
    }
    [Fact]
    public void Read_snapshot_and_constructor_isolate_mutable_input_collections()
    {
        var callerTrace = new[] { "stable" };
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, callerTrace), Array.Empty<IWorldIntentHandler<TestState>>());

        callerTrace[0] = "caller-mutated";
        var snapshot = kernel.ReadSnapshot();
        ((string[])snapshot.State.Trace)[0] = "reader-mutated";

        var current = kernel.ReadSnapshot();
        Assert.Equal(0, snapshot.Revision);
        Assert.Equal("stable", current.State.Trace[0]);
    }

    [Fact]
    public void Duplicate_event_id_rejects_transaction_without_partial_commit()
    {
        var kernel = new WorldTransactionCoordinator<TestState>(
            new TestState(10, []), Array.Empty<IWorldIntentHandler<TestState>>());
        var firstEvent = new WorldEvent("event-once", new WorldDay(1), "changed", "world", "first");

        var first = kernel.CommitSnapshot("event-tx-1", 0, new WorldDay(1),
            state => (state with { Balance = 11 }, new[] { firstEvent }));
        var duplicate = kernel.CommitSnapshot("event-tx-2", 1, new WorldDay(1),
            state => (state with { Balance = 12 }, new[] { firstEvent }));

        Assert.True(first.Committed);
        Assert.False(duplicate.Committed);
        Assert.Equal("invalid_or_duplicate_world_event", duplicate.RejectionReason);
        Assert.Equal(11, kernel.State.Balance);
        Assert.Equal(1, kernel.Revision);
        Assert.Single(kernel.EventLog);
    }

}
