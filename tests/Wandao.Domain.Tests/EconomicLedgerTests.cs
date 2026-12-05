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
    public void Loan_disbursement_and_maturity_repayment_preserve_cash_and_record_debt()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [], [], [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("borrower", "home", EconomicAccountKind.Household, "CNY", 1_000),
                new EconomicAccount("lender", "bank", EconomicAccountKind.Lender, "CNY", 2_000)
            ]);
        var kernel = new IntegratedWorldKernel(initial);

        var issued = kernel.IssueLoan("loan-issue-tx", 0, new WorldDay(10),
            "loan-1", "borrower", "lender", 1_000, 3_600, 370);

        Assert.True(issued.Committed, issued.RejectionReason);
        Assert.Equal(2_000, kernel.State.EconomicAccountItems.Single(x => x.Id == "borrower").Balance);
        Assert.Equal(1_000, kernel.State.EconomicAccountItems.Single(x => x.Id == "lender").Balance);

        var settlement = EconomicLedgerEngine.AccrueAndSettleDebts(
            kernel.State.EconomicAccountItems,
            kernel.State.EconomicLedgerItems,
            kernel.State.EconomicDebtItems,
            370);

        Assert.Equal(640, settlement.Accounts.Single(x => x.Id == "borrower").Balance);
        Assert.Equal(2_360, settlement.Accounts.Single(x => x.Id == "lender").Balance);
        Assert.False(settlement.Debts.Single().Active);
        Assert.Equal(2, settlement.Entries.Count);
        Assert.Equal(3_000, settlement.Accounts.Sum(x => x.Balance));
    }

    [Fact]
    public void Matured_debt_that_cannot_be_paid_remains_open_with_accrued_interest()
    {
        var accounts = new[]
        {
            new EconomicAccount("borrower", "home", EconomicAccountKind.Household, "CNY", 0),
            new EconomicAccount("lender", "bank", EconomicAccountKind.Lender, "CNY", 500)
        };
        var debts = new[]
        {
            new EconomicDebtContract("debt-1", "borrower", "lender",
                100, 3_600, 1, 361)
        };

        var result = EconomicLedgerEngine.AccrueAndSettleDebts(accounts, [], debts, 361);

        Assert.True(result.Debts.Single().Active);
        Assert.Equal(36, result.Debts.Single().AccruedInterest);
        Assert.Equal(100, result.Debts.Single().PrincipalOutstanding);
        Assert.Empty(result.Entries);
        Assert.Equal(0, result.Accounts.Single(x => x.Id == "borrower").Balance);
    }

    [Fact]
    public void Market_clearing_matches_orders_by_price_and_time_and_moves_inventory_and_cash()
    {
        var accounts = new[]
        {
            new EconomicAccount("buyer", "home", EconomicAccountKind.Household, "CNY", 100),
            new EconomicAccount("seller", "shop", EconomicAccountKind.Merchant, "CNY", 0)
        };
        var inventory = new[] { new EconomicInventory("seller", "灵米", 4) };
        var orders = new[]
        {
            new MarketOrder("buy-1", "river", "灵米", MarketOrderSide.Buy,
                "buyer", 5, 5, 12, 10),
            new MarketOrder("sell-1", "river", "灵米", MarketOrderSide.Sell,
                "seller", 4, 4, 10, 10)
        };

        var result = EconomicLedgerEngine.ClearMarket(accounts, [], inventory, orders, 10);

        Assert.Equal(60, result.Accounts.Single(x => x.Id == "buyer").Balance);
        Assert.Equal(40, result.Accounts.Single(x => x.Id == "seller").Balance);
        Assert.Equal(0, result.Inventories.Single(x => x.AccountId == "seller").Quantity);
        Assert.Equal(4, result.Inventories.Single(x => x.AccountId == "buyer").Quantity);
        Assert.Equal(1, result.Orders.Single(x => x.Id == "buy-1").RemainingQuantity);
        Assert.Equal(0, result.Orders.Single(x => x.Id == "sell-1").RemainingQuantity);
        Assert.Equal(40, Assert.Single(result.Entries).Amount);
        Assert.Single(result.TradeSummaries);
        Assert.Equal(100, accounts.Sum(x => x.Balance));
    }

    [Fact]
    public void Daily_economy_phase_clears_market_pays_rent_and_accrues_unpaid_debt_together()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [], [], [new Region("river", "河谷", Warehouse: 100)], [], []),
            Land: [new LandParcel("field", "river", 2, 80, "owner")],
            EconomicAccounts:
            [
                new EconomicAccount("buyer", "home", EconomicAccountKind.Household, "CNY", 1_000),
                new EconomicAccount("seller", "shop", EconomicAccountKind.Merchant, "CNY", 0),
                new EconomicAccount("tenant", "tenant", EconomicAccountKind.Household, "CNY", 30),
                new EconomicAccount("owner", "owner", EconomicAccountKind.Household, "CNY", 0),
                new EconomicAccount("borrower", "borrower", EconomicAccountKind.Household, "CNY", 0),
                new EconomicAccount("lender", "lender", EconomicAccountKind.Lender, "CNY", 500)
            ],
            EconomicInventories: [new EconomicInventory("seller", "灵米", 10)],
            MarketOrders:
            [
                new MarketOrder("buy", "river", "灵米", MarketOrderSide.Buy, "buyer", 5, 5, 12, 10),
                new MarketOrder("sell", "river", "灵米", MarketOrderSide.Sell, "seller", 5, 5, 10, 10)
            ],
            LandLeases:
            [
                new LandLeaseContract("lease", "field", "owner", "tenant", 20, 30, 11)
            ],
            EconomicDebts:
            [
                new EconomicDebtContract("debt", "borrower", "lender", 100, 3_600, 1, 11)
            ]);

        var next = new EconomyDailyPhase().Execute(initial,
            new WorldTickContext("economy-day-11", new WorldDay(11), 0));

        Assert.Equal(950, next.EconomicAccountItems.Single(x => x.Id == "buyer").Balance);
        Assert.Equal(50, next.EconomicAccountItems.Single(x => x.Id == "seller").Balance);
        Assert.Equal(10, next.EconomicAccountItems.Single(x => x.Id == "tenant").Balance);
        Assert.Equal(20, next.EconomicAccountItems.Single(x => x.Id == "owner").Balance);
        Assert.Equal(1, next.EconomicDebtItems.Single().AccruedInterest);
        Assert.True(next.EconomicDebtItems.Single().Active);
        Assert.Equal(2, next.EconomicLedgerItems.Count);
        Assert.Equal(5, next.EconomicInventoryItems.Single(x => x.AccountId == "buyer").Quantity);
        Assert.Equal(0, next.MarketOrderItems.Single(x => x.Id == "buy").RemainingQuantity);
        Assert.Equal(0, next.MarketOrderItems.Single(x => x.Id == "sell").RemainingQuantity);
        Assert.Equal(1_530, next.EconomicAccountItems.Sum(x => x.Balance));
        Assert.Equal(1_530, initial.EconomicAccountItems.Sum(x => x.Balance));
    }

    [Fact]
    public void Economy_phase_collects_land_tax_into_granary_and_posts_fiscal_cost_to_ledger()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(89, [], [
                new Household("home", "river", Population: 10, Grain: 100,
                    Farmland: 2, TaxRate: 10, ChildCount: 2, AdultCount: 8)
            ], [
                new Region("river", "河谷", Warehouse: 100, Capacity: 500,
                    TreasuryAccountId: "treasury", FiscalExpenseAccountId: "expense")
            ], [], [], WeatherSeed: 17, TaxCost: 1),
            Land: [new LandParcel("field", "river", 2, 80, "home")],
            EconomicAccounts:
            [
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
                new EconomicAccount("expense", "public-works", EconomicAccountKind.Business, "CNY", 0)
            ]);

        var next = new EconomyDailyPhase().Execute(initial,
            new WorldTickContext("tax-day-90", new WorldDay(90), 0));

        Assert.Equal(98, next.Society.Regions.Single().Warehouse);
        Assert.Equal(98, next.Society.Households.Single().Grain);
        Assert.Equal(90, next.Society.Households.Single().LastTaxDay);
        Assert.Equal(99, next.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(1, next.EconomicAccountItems.Single(x => x.Id == "expense").Balance);
        Assert.Equal("tax_collection_cost", Assert.Single(next.EconomicLedgerItems).EntryType);
        Assert.Equal(100, next.EconomicAccountItems.Sum(x => x.Balance));
        Assert.Equal(100, initial.EconomicAccountItems.Sum(x => x.Balance));
    }

    [Fact]
    public void Economy_phase_does_not_tax_grain_reserved_for_daily_household_rations()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(89, [], [
                new Household("home", "river", Population: 10, Grain: 10,
                    Farmland: 2, TaxRate: 10, ChildCount: 2, AdultCount: 8)
            ], [
                new Region("river", "河谷", Warehouse: 100, Capacity: 500,
                    TreasuryAccountId: "treasury", FiscalExpenseAccountId: "expense")
            ], [], [], WeatherSeed: 17, TaxCost: 1),
            Land: [new LandParcel("field", "river", 2, 80, "home")],
            EconomicAccounts:
            [
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
                new EconomicAccount("expense", "public-works", EconomicAccountKind.Business, "CNY", 0)
            ]);

        var next = new EconomyDailyPhase().Execute(initial,
            new WorldTickContext("tax-no-food", new WorldDay(90), 0));

        Assert.Equal(10, next.Society.Households.Single().Grain);
        Assert.Equal(0, next.Society.Households.Single().LastTaxDay);
        Assert.Empty(next.EconomicLedgerItems);
    }

    [Fact]
    public void Lease_settlement_pays_due_rent_and_carries_unpaid_rent_as_arrears()
    {
        var accounts = new[]
        {
            new EconomicAccount("tenant", "tenant", EconomicAccountKind.Household, "CNY", 20),
            new EconomicAccount("owner", "owner", EconomicAccountKind.Household, "CNY", 0),
            new EconomicAccount("poor-tenant", "poor", EconomicAccountKind.Household, "CNY", 3),
            new EconomicAccount("owner-2", "owner-2", EconomicAccountKind.Household, "CNY", 0)
        };
        var leases = new[]
        {
            new LandLeaseContract("lease-paid", "field-1", "owner", "tenant",
                15, 30, 10, Arrears: 5),
            new LandLeaseContract("lease-arrears", "field-2", "owner-2", "poor-tenant",
                8, 30, 10)
        };

        var result = EconomicLedgerEngine.SettleDueLeases(accounts, [], leases, 10);

        Assert.Equal(0, result.Accounts.Single(x => x.Id == "tenant").Balance);
        Assert.Equal(20, result.Accounts.Single(x => x.Id == "owner").Balance);
        Assert.Equal(8, result.Leases.Single(x => x.Id == "lease-arrears").Arrears);
        Assert.Equal(40, result.Leases.Single(x => x.Id == "lease-paid").NextDueDay);
        Assert.Equal(1, result.Entries.Count);
        Assert.Equal(20, result.Entries[0].Amount);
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
        Assert.Equal(5, accounts.Sum(x => x.Balance));
        Assert.Equal(5, result.Accounts.Sum(x => x.Balance));
    }
}
