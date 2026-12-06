using Wandao.Domain;

namespace Wandao.Infrastructure;

/// <summary>
/// Replaceable persistence port for the Godot client. Platform-specific storage owns only bytes;
/// the domain state and checkpoint policy remain authoritative in the application layer.
/// </summary>
public interface IWorldSaveStore
{
    Task<WorldSaveCheckpoint?> SaveIfDueAsync(
        IntegratedWorldState state,
        long worldRevision,
        CancellationToken cancellationToken = default);

    Task<WorldSaveArchive> LoadLatestAsync(CancellationToken cancellationToken = default);
}
