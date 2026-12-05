namespace Wandao.Domain;

/// <summary>Only component allowed to commit cross-domain changes.</summary>
public sealed class WorldTransactionCoordinator
{
    public WorldCommitResult Commit(WorldState current, WorldChangeSet proposal)
    {
        ArgumentNullException.ThrowIfNull(current);
        ArgumentNullException.ThrowIfNull(proposal);
        if (string.IsNullOrWhiteSpace(proposal.TransactionId))
            return WorldCommitResult.Rejected("transaction_id_required", current);
        if (string.IsNullOrWhiteSpace(proposal.ModuleId))
            return WorldCommitResult.Rejected("module_id_required", current);
        if (proposal.ExpectedWorldVersion != current.Version)
            return WorldCommitResult.Rejected("world_version_conflict", current);
        if (current.AppliedTransactionIds.Contains(proposal.TransactionId))
            return WorldCommitResult.Rejected("duplicate_transaction", current);

        var aggregated = new SortedDictionary<string, long>(StringComparer.Ordinal);
        foreach (var delta in proposal.ResourceDeltas)
        {
            if (string.IsNullOrWhiteSpace(delta.ResourceId))
                return WorldCommitResult.Rejected("resource_id_required", current);
            try { aggregated[delta.ResourceId] = checked(aggregated.GetValueOrDefault(delta.ResourceId) + delta.Amount); }
            catch (OverflowException) { return WorldCommitResult.Rejected("resource_delta_overflow", current); }
        }

        var nextResources = current.Resources.ToDictionary(pair => pair.Key, pair => pair.Value, StringComparer.Ordinal);
        foreach (var (resourceId, amount) in aggregated)
        {
            var before = nextResources.GetValueOrDefault(resourceId);
            long after;
            try { after = checked(before + amount); }
            catch (OverflowException) { return WorldCommitResult.Rejected("resource_balance_overflow", current); }
            if (after < 0) return WorldCommitResult.Rejected("insufficient_resource:" + resourceId, current);
            nextResources[resourceId] = after;
        }

        var eventIds = new HashSet<string>(StringComparer.Ordinal);
        foreach (var item in proposal.Events)
            if (string.IsNullOrWhiteSpace(item.EventId) || string.IsNullOrWhiteSpace(item.Type) || !eventIds.Add(item.EventId))
                return WorldCommitResult.Rejected("invalid_or_duplicate_event_id", current);

        var nextVersion = checked(current.Version + 1);
        var receipts = new HashSet<string>(current.AppliedTransactionIds, StringComparer.Ordinal) { proposal.TransactionId };
        var next = current with { Version = nextVersion, Resources = nextResources, AppliedTransactionIds = receipts };
        var ledger = aggregated.Where(pair => pair.Value != 0)
            .Select(pair => new LedgerEntry(proposal.TransactionId, proposal.ModuleId,
                pair.Key, pair.Value, current.Day, nextVersion)).ToArray();
        return new WorldCommitResult(true, null, next, ledger, proposal.Events.ToArray());
    }
}
