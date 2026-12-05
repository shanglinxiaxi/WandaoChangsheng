using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class EconomicLedgerTests
{
    private static IntegratedWorldState State() => new(
        new SocietyState(10, [], [], [new Region("river", "河谷")], [], []),
        EconomicAccounts:
        [
            new EconomicAccount("household-cash", "home-1", EconomicAccountKind.Household,
                "CNY", 1_000, CreditLimit: 100),
            new EconomicAccount("merchant-cash", "merchant-1", EconomicAccountKind.Merchant,
                "CNY", 200)
        ]);

    [Fact]
    public void Kernel_transfer_posts_balanced_entry_and_updates_both_accounts_atomically()
    {
        var kernel = new IntegratedWorldKernel(State());

        var result = kernel.TransferFunds("purchase-1", 0, new WorldDay(10),
            "household-cash", "merchant-cash", 125, "market_purchase", "order-1");

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(875, kernel.State.EconomicAccountItems.Single(x => x.Id == "household-cash").Balance);
        Assert.Equal(325, kernel.State.EconomicAccountItems.Single(x => x.Id == "merchant-cash").Balance);
        var entry = Assert.Single(kernel.State.EconomicLedgerItems);
        Assert.Equal(125, entry.Amount);
        Assert.Equal("household-cash", entry.DebitAccountId);
        Assert.Equal("merchant-cash", entry.CreditAccountId);
        Assert.Equal(1, kernel.Revision);
        Assert.Single(kernel.EventLog);
        Assert.Single(kernel.State.EventItems);
    }

    [Fact]
    public void Failed_transfer_does_not_change_balances_ledger_events_or_revision()
    {
        var initial = State() with
        {
            EconomicAccounts =
            [
                new EconomicAccount("household-cash", "home-1", EconomicAccountKind.Household,
                    "CNY", 10),
                new EconomicAccount("merchant-cash", "merchant-1", EconomicAccountKind.Merchant,
                    "CNY", 200)
            ]
        };
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.TransferFunds("purchase-too-large", 0, new WorldDay(10),
            "household-cash", "merchant-cash", 100, "market_purchase", "order-2");

        Assert.False(result.Committed);
        Assert.Contains("insufficient_funds_or_credit", result.RejectionReason);
        Assert.Equal(10, kernel.State.EconomicAccountItems.Single(x => x.Id == "household-cash").Balance);
        Assert.Equal(200, kernel.State.EconomicAccountItems.Single(x => x.Id == "merchant-cash").Balance);
        Assert.Empty(kernel.State.EconomicLedgerItems);
        Assert.Empty(kernel.State.EventItems);
        Assert.Empty(kernel.EventLog);
        Assert.Equal(0, kernel.Revision);
    }

    [Fact]
    public void Ledger_rejects_currency_mismatch_and_preserves_input_collections()
    {
        var accounts = new[]
        {
            new EconomicAccount("a", "owner-a", EconomicAccountKind.Household, "CNY", 100),
            new EconomicAccount("b", "owner-b", EconomicAccountKind.Merchant, "USD", 100)
        };
        var result = EconomicLedgerEngine.Transfer(accounts, [], "fx-1", 10,
            "a", "b", 10, "transfer", "test");

        Assert.False(result.Success);
        Assert.Equal("ledger_currency_mismatch", result.RejectionReason);
        Assert.Equal(100, accounts[0].Balance);
        Assert.Equal(100, accounts[1].Balance);
        Assert.Empty(result.Entries);
    }

    [Fact]
    public void Account_credit_limit_is_enforced_without_minting_currency()
    {
        var accounts = new[]
        {
            new EconomicAccount("a", "owner-a", EconomicAccountKind.Household, "CNY", 5, CreditLimit: 10),
            new EconomicAccount("b", "owner-b", EconomicAccountKind.Merchant, "CNY", 0)
        };
        var result = EconomicLedgerEngine.Transfer(accounts, [], "credit-1", 10,
            "a", "b", 12, "credit_purchase", "test");

        Assert.True(result.Success);
        Assert.Equal(-7, result.Accounts.Single(x => x.Id == "a").Balance);
        Assert.Equal(12, result.Accounts.Single(x => x.Id == "b").Balance);
        Assert.Equal(0, accounts.Sum(x => x.Balance));
        Assert.Equal(5, result.Accounts.Sum(x => x.Balance));
    }
}
