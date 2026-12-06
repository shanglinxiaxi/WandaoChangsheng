using Wandao.Domain;

namespace Wandao.Infrastructure;

/// <summary>
/// Replaceable persistence port for game clients. Platform-specific storage owns only bytes;
/// world state and checkpoint policy remain authoritative in the domain/application boundary.
/// </summary>
public interface IWorldSaveStore
{
    Task<WorldSaveCheckpoint?> SaveIfDueAsync(
        IntegratedWorldState state,
        long worldRevision,
        CancellationToken cancellationToken = default);

    Task<WorldSaveArchive> LoadLatestAsync(CancellationToken cancellationToken = default);
}
