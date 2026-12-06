using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldTransactionCoordinatorTests
{
    private sealed class State(int balance) : IWorldState<State>
    {
        public int Balance { get; set; } = balance;
        public State DeepClone() => new(Balance);
        public IReadOnlyList<string> ValidateInvariants() =>
            Balance < 0 ? ["余额不能为负数"] : [];
    }

    private sealed class DebitHandler : IWorldIntentHandler<State>
    {
        public string IntentType => "debit";
        public void Validate(State candidate, WorldIntent intent)
        {
            if (!int.TryParse(intent.Payload, out var amount) || amount <= 0)
                throw new InvalidOperationException("扣款金额无效");
            if (candidate.Balance < amount)
                throw new InvalidOperationException("余额不足");
        }
        public IReadOnlyList<WorldEvent> Apply(State candidate, WorldIntent intent, WorldDay day)
        {
            var amount = int.Parse(intent.Payload);
            candidate.Balance -= amount;
            return [new WorldEvent(intent.IntentId, day, "debit", intent.AggregateId, amount.ToString())];
        }
    }

    [Fact]
    public void Failed_later_intent_rolls_back_earlier_intent()
    {
        var coordinator = new WorldTransactionCoordinator<State>(new State(100), [new DebitHandler()]);
        var result = coordinator.Commit([
            new("a", "wallet", "debit", "30", []),
            new("b", "wallet", "debit", "100", [])
        ], new WorldDay(1));

        Assert.False(result.Committed);
        Assert.Equal(100, coordinator.State.Balance);
        Assert.Empty(coordinator.EventLog);
    }

    [Fact]
    public void Successful_transaction_commits_state_and_events_once()
    {
        var coordinator = new WorldTransactionCoordinator<State>(new State(100), [new DebitHandler()]);
        var result = coordinator.Commit([
            new("a", "wallet", "debit", "30", [])
        ], new WorldDay(1));

        Assert.True(result.Committed);
        Assert.Equal(70, coordinator.State.Balance);
        Assert.Single(coordinator.EventLog);
    }

    [Fact]
    public void Duplicate_intent_id_cannot_be_applied_twice()
    {
        var coordinator = new WorldTransactionCoordinator<State>(new State(100), [new DebitHandler()]);
        var intent = new WorldIntent("once", "wallet", "debit", "30", []);
        Assert.True(coordinator.Commit([intent], new WorldDay(1)).Committed);

        var duplicate = coordinator.Commit([intent], new WorldDay(1));
        Assert.False(duplicate.Committed);
        Assert.Equal(70, coordinator.State.Balance);
        Assert.Single(coordinator.EventLog);
    }
}
