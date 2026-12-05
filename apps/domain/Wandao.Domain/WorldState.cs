namespace Wandao.Domain;

/// <summary>Immutable snapshot owned by the world kernel.</summary>
public sealed record WorldState(long Day, long Version,
    IReadOnlyDictionary<string, long> Resources,
    IReadOnlySet<string> AppliedTransactionIds)
{
    public static WorldState Empty { get; } = new(1, 0,
        new Dictionary<string, long>(StringComparer.Ordinal),
        new HashSet<string>(StringComparer.Ordinal));
}
public sealed record ResourceDelta(string ResourceId, long Amount);
public sealed record DomainEvent(string EventId, string Type, string Payload);
public sealed record WorldChangeSet(string TransactionId, string ModuleId,
    long ExpectedWorldVersion, IReadOnlyList<ResourceDelta> ResourceDeltas,
    IReadOnlyList<DomainEvent> Events);
public sealed record LedgerEntry(string TransactionId, string ModuleId,
    string ResourceId, long Delta, long Day, long WorldVersion);
public sealed record WorldCommitResult(bool Succeeded, string? Error,
    WorldState State, IReadOnlyList<LedgerEntry> Ledger, IReadOnlyList<DomainEvent> Events)
{
    public static WorldCommitResult Rejected(string error, WorldState state) =>
        new(false, error, state, Array.Empty<LedgerEntry>(), Array.Empty<DomainEvent>());
}
