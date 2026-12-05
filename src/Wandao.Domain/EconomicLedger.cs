namespace Wandao.Domain;

public enum EconomicAccountKind { Household, Merchant, Business, Government, Lender }
public enum MarketOrderSide { Buy, Sell }

public sealed record EconomicAccount(
    string Id,
    string OwnerId,
    EconomicAccountKind Kind,
    string CurrencyCode,
    long Balance,
    long CreditLimit = 0,
    bool Active = true);

public sealed record EconomicLedgerEntry(
    string Id,
    int Day,
    string DebitAccountId,
    string CreditAccountId,
    long Amount,
    string EntryType,
    string ReferenceId);

public sealed record EconomicInventory(
    string AccountId,
    string CommodityId,
    long Quantity);

public sealed record MarketOrder(
    string Id,
    string RegionId,
    string CommodityId,
    MarketOrderSide Side,
    string AccountId,
    long Quantity,
    long RemainingQuantity,
    long LimitPrice,
    int CreatedDay,
    bool Active = true);

public sealed record LandLeaseContract(
    string Id,
    string ParcelId,
    string LessorAccountId,
    string LesseeAccountId,
    long RentPerPeriod,
    int PeriodDays,
    int NextDueDay,
    long Arrears = 0,
    bool Active = true);

public sealed record EconomicDebtContract(
    string Id,
    string BorrowerAccountId,
    string LenderAccountId,
    long PrincipalOutstanding,
    int AnnualInterestBasisPoints,
    int LastAccruedDay,
    int DueDay,
    long AccruedInterest = 0,
    long InterestRemainder = 0,
    bool Active = true);

public sealed record EconomicLedgerTransferResult(
    bool Success,
    string? RejectionReason,
    IReadOnlyList<EconomicAccount> Accounts,
    IReadOnlyList<EconomicLedgerEntry> Entries);

public sealed record EconomicMarketResult(
    IReadOnlyList<EconomicAccount> Accounts,
    IReadOnlyList<EconomicLedgerEntry> Entries,
    IReadOnlyList<EconomicInventory> Inventories,
    IReadOnlyList<MarketOrder> Orders,
    IReadOnlyList<string> TradeSummaries);

public sealed record EconomicLeaseSettlementResult(
    IReadOnlyList<EconomicAccount> Accounts,
    IReadOnlyList<EconomicLedgerEntry> Entries,
    IReadOnlyList<LandLeaseContract> Leases,
    IReadOnlyList<string> SettlementSummaries);

public sealed record EconomicDebtSettlementResult(
    IReadOnlyList<EconomicAccount> Accounts,
    IReadOnlyList<EconomicLedgerEntry> Entries,
    IReadOnlyList<EconomicDebtContract> Debts,
    IReadOnlyList<string> SettlementSummaries);

/// <summary>
/// Double-entry cash ledger. Every transfer debits one account and credits another by
/// the same amount; no operation can mint or destroy currency.
/// </summary>
public static class EconomicLedgerEngine
{
    public static EconomicLedgerTransferResult Transfer(
        IReadOnlyList<EconomicAccount> accounts,
        IReadOnlyList<EconomicLedgerEntry> entries,
        string entryId,
        int day,
        string debitAccountId,
        string creditAccountId,
        long amount,
        string entryType,
        string referenceId)
    {
        if (accounts is null) throw new ArgumentNullException(nameof(accounts));
        if (entries is null) throw new ArgumentNullException(nameof(entries));
        if (string.IsNullOrWhiteSpace(entryId) || string.IsNullOrWhiteSpace(entryType) ||
            string.IsNullOrWhiteSpace(referenceId) || day < 1 || amount <= 0 ||
            string.IsNullOrWhiteSpace(debitAccountId) || string.IsNullOrWhiteSpace(creditAccountId) ||
            debitAccountId == creditAccountId)
            return Reject("invalid_ledger_transfer", accounts, entries);

        if (entries.Any(entry => entry.Id == entryId))
            return Reject("duplicate_ledger_entry", accounts, entries);

        var debitIndex = FindAccount(accounts, debitAccountId);
        var creditIndex = FindAccount(accounts, creditAccountId);
        if (debitIndex < 0 || creditIndex < 0)
            return Reject("ledger_account_not_found", accounts, entries);

        var debit = accounts[debitIndex];
        var credit = accounts[creditIndex];
        if (!debit.Active || !credit.Active)
            return Reject("ledger_account_inactive", accounts, entries);
        if (!StringComparer.Ordinal.Equals(debit.CurrencyCode, credit.CurrencyCode))
            return Reject("ledger_currency_mismatch", accounts, entries);

        long nextDebit;
        long nextCredit;
        try
        {
            nextDebit = checked(debit.Balance - amount);
            nextCredit = checked(credit.Balance + amount);
        }
        catch (OverflowException)
        {
            return Reject("ledger_balance_overflow", accounts, entries);
        }

        if (nextDebit < -debit.CreditLimit)
            return Reject("insufficient_funds_or_credit", accounts, entries);

        var nextAccounts = accounts.ToArray();
        nextAccounts[debitIndex] = debit with { Balance = nextDebit };
        nextAccounts[creditIndex] = credit with { Balance = nextCredit };
        var nextEntries = entries.Append(new EconomicLedgerEntry(
            entryId, day, debitAccountId, creditAccountId, amount, entryType, referenceId)).ToArray();
        return new EconomicLedgerTransferResult(true, null, nextAccounts, nextEntries);
    }

    public static EconomicMarketResult ClearMarket(
        IReadOnlyList<EconomicAccount> accounts,
        IReadOnlyList<EconomicLedgerEntry> entries,
        IReadOnlyList<EconomicInventory> inventories,
        IReadOnlyList<MarketOrder> orders,
        int day)
    {
        var workingAccounts = accounts.ToList();
        var workingEntries = entries.ToList();
        var workingInventory = inventories.ToDictionary(
            item => (item.AccountId, item.CommodityId),
            item => item.Quantity);
        var workingOrders = orders.ToDictionary(order => order.Id, StringComparer.Ordinal);
        var summaries = new List<string>();
        var sequence = 0;

        var buyOrders = orders.Where(order => order.Active && order.Side == MarketOrderSide.Buy &&
                order.RemainingQuantity > 0 && order.CreatedDay <= day)
            .OrderByDescending(order => order.LimitPrice)
            .ThenBy(order => order.CreatedDay)
            .ThenBy(order => order.Id, StringComparer.Ordinal)
            .ToArray();
        var sellOrders = orders.Where(order => order.Active && order.Side == MarketOrderSide.Sell &&
                order.RemainingQuantity > 0 && order.CreatedDay <= day)
            .OrderBy(order => order.LimitPrice)
            .ThenBy(order => order.CreatedDay)
            .ThenBy(order => order.Id, StringComparer.Ordinal)
            .ToArray();

        foreach (var originalBuy in buyOrders)
        {
            var buy = workingOrders[originalBuy.Id];
            foreach (var originalSell in sellOrders)
            {
                buy = workingOrders[originalBuy.Id];
                var sell = workingOrders[originalSell.Id];
                if (buy.RemainingQuantity <= 0) break;
                if (sell.RemainingQuantity <= 0 ||
                    buy.RegionId != sell.RegionId ||
                    buy.CommodityId != sell.CommodityId)
                    continue;
                if (buy.LimitPrice < sell.LimitPrice) break;
                if (buy.AccountId == sell.AccountId) continue;

                var sellerKey = (sell.AccountId, sell.CommodityId);
                var availableStock = workingInventory.GetValueOrDefault(sellerKey);
                var buyer = workingAccounts.FirstOrDefault(account => account.Id == buy.AccountId);
                if (buyer is null) continue;
                var availableCash = buyer.Balance + buyer.CreditLimit;
                if (availableCash <= 0) continue;

                var tradePrice = sell.LimitPrice;
                var affordable = availableCash / tradePrice;
                var quantity = Math.Min(
                    Math.Min(buy.RemainingQuantity, sell.RemainingQuantity),
                    Math.Min(availableStock, affordable));
                if (quantity <= 0) continue;

                var amount = checked(quantity * tradePrice);
                var entryId = $"market:{buy.Id}:{sell.Id}:{sequence++}";
                var transfer = Transfer(workingAccounts, workingEntries, entryId, day,
                    buy.AccountId, sell.AccountId, amount, "market_trade",
                    buy.Id + "|" + sell.Id);
                if (!transfer.Success) continue;

                workingAccounts = transfer.Accounts.ToList();
                workingEntries = transfer.Entries.ToList();
                workingInventory[sellerKey] = availableStock - quantity;
                var buyerKey = (buy.AccountId, buy.CommodityId);
                workingInventory[buyerKey] = checked(
                    workingInventory.GetValueOrDefault(buyerKey) + quantity);

                workingOrders[buy.Id] = buy with
                {
                    RemainingQuantity = buy.RemainingQuantity - quantity,
                    Active = buy.RemainingQuantity - quantity > 0
                };
                workingOrders[sell.Id] = sell with
                {
                    RemainingQuantity = sell.RemainingQuantity - quantity,
                    Active = sell.RemainingQuantity - quantity > 0
                };
                summaries.Add($"市场成交 {buy.CommodityId} {quantity} 单位，单价 {tradePrice}");
            }
        }

        var inventoryResult = workingInventory
            .OrderBy(pair => pair.Key.AccountId, StringComparer.Ordinal)
            .ThenBy(pair => pair.Key.CommodityId, StringComparer.Ordinal)
            .Select(pair => new EconomicInventory(pair.Key.AccountId, pair.Key.CommodityId, pair.Value))
            .ToArray();
        return new EconomicMarketResult(
            workingAccounts.AsReadOnly(),
            workingEntries.AsReadOnly(),
            inventoryResult,
            workingOrders.Values.OrderBy(order => order.Id, StringComparer.Ordinal).ToArray(),
            summaries.AsReadOnly());
    }

    public static EconomicLeaseSettlementResult SettleDueLeases(
        IReadOnlyList<EconomicAccount> accounts,
        IReadOnlyList<EconomicLedgerEntry> entries,
        IReadOnlyList<LandLeaseContract> leases,
        int day)
    {
        var workingAccounts = accounts.ToList();
        var workingEntries = entries.ToList();
        var updatedLeases = new List<LandLeaseContract>(leases.Count);
        var summaries = new List<string>();

        foreach (var lease in leases.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            if (!lease.Active || lease.NextDueDay > day)
            {
                updatedLeases.Add(lease);
                continue;
            }

            var periodsDue = (day - lease.NextDueDay) / lease.PeriodDays + 1;
            var rentDue = checked(lease.RentPerPeriod * periodsDue);
            var totalDue = checked(rentDue + lease.Arrears);
            var nextDueDay = checked(lease.NextDueDay + periodsDue * lease.PeriodDays);
            if (totalDue == 0)
            {
                updatedLeases.Add(lease with { NextDueDay = nextDueDay, Arrears = 0 });
                continue;
            }

            var transfer = Transfer(workingAccounts, workingEntries,
                $"lease:{lease.Id}:settle:{day}", day,
                lease.LesseeAccountId, lease.LessorAccountId, totalDue,
                "land_rent", lease.Id);
            if (transfer.Success)
            {
                workingAccounts = transfer.Accounts.ToList();
                workingEntries = transfer.Entries.ToList();
                updatedLeases.Add(lease with { NextDueDay = nextDueDay, Arrears = 0 });
                summaries.Add($"租赁 {lease.Id} 已结清租金 {totalDue}");
            }
            else
            {
                updatedLeases.Add(lease with { NextDueDay = nextDueDay, Arrears = totalDue });
                summaries.Add($"租赁 {lease.Id} 租金未结，形成欠租 {totalDue}");
            }
        }

        return new EconomicLeaseSettlementResult(
            workingAccounts.AsReadOnly(),
            workingEntries.AsReadOnly(),
            updatedLeases.AsReadOnly(),
            summaries.AsReadOnly());
    }

    public static EconomicDebtSettlementResult AccrueAndSettleDebts(
        IReadOnlyList<EconomicAccount> accounts,
        IReadOnlyList<EconomicLedgerEntry> entries,
        IReadOnlyList<EconomicDebtContract> debts,
        int day)
    {
        const long annualDenominator = 3_600_000;
        var workingAccounts = accounts.ToList();
        var workingEntries = entries.ToList();
        var updatedDebts = new List<EconomicDebtContract>(debts.Count);
        var summaries = new List<string>();

        foreach (var debt in debts.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            if (!debt.Active)
            {
                updatedDebts.Add(debt);
                continue;
            }
            if (day < debt.LastAccruedDay)
                throw new InvalidOperationException("债务计息日期不能倒退：" + debt.Id);

            var elapsedDays = day - debt.LastAccruedDay;
            var numerator = (System.Numerics.BigInteger)debt.PrincipalOutstanding *
                debt.AnnualInterestBasisPoints * elapsedDays + debt.InterestRemainder;
            var interest = numerator / annualDenominator;
            var remainder = numerator % annualDenominator;
            if (interest > long.MaxValue)
                throw new OverflowException("债务利息超出可表示范围：" + debt.Id);
            var accruedInterest = checked(debt.AccruedInterest + (long)interest);
            var accrued = debt with
            {
                LastAccruedDay = day,
                AccruedInterest = accruedInterest,
                InterestRemainder = (long)remainder
            };

            if (day < debt.DueDay)
            {
                updatedDebts.Add(accrued);
                continue;
            }

            var amountDue = checked(accrued.PrincipalOutstanding + accrued.AccruedInterest);
            if (amountDue == 0)
            {
                updatedDebts.Add(accrued with { Active = false });
                continue;
            }

            var transfer = Transfer(workingAccounts, workingEntries,
                $"debt:{debt.Id}:repayment:{day}", day,
                debt.BorrowerAccountId, debt.LenderAccountId, amountDue,
                "debt_repayment", debt.Id);
            if (transfer.Success)
            {
                workingAccounts = transfer.Accounts.ToList();
                workingEntries = transfer.Entries.ToList();
                updatedDebts.Add(accrued with
                {
                    PrincipalOutstanding = 0,
                    AccruedInterest = 0,
                    InterestRemainder = 0,
                    Active = false
                });
                summaries.Add($"债务 {debt.Id} 已偿还本息 {amountDue}");
            }
            else
            {
                updatedDebts.Add(accrued);
                summaries.Add($"债务 {debt.Id} 到期未能偿还，继续计入欠款 {amountDue}");
            }
        }

        return new EconomicDebtSettlementResult(
            workingAccounts.AsReadOnly(),
            workingEntries.AsReadOnly(),
            updatedDebts.AsReadOnly(),
            summaries.AsReadOnly());
    }

    private static int FindAccount(IReadOnlyList<EconomicAccount> accounts, string id)
    {
        for (var index = 0; index < accounts.Count; index++)
            if (StringComparer.Ordinal.Equals(accounts[index].Id, id))
                return index;
        return -1;
    }

    private static EconomicLedgerTransferResult Reject(
        string reason,
        IReadOnlyList<EconomicAccount> accounts,
        IReadOnlyList<EconomicLedgerEntry> entries) =>
        new(false, reason, accounts, entries);
}
