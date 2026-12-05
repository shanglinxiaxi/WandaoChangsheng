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
        ArgumentNullException.ThrowIfNull(accounts);
        ArgumentNullException.ThrowIfNull(entries);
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
