namespace Wandao.Domain;

/// <summary>Modules read a snapshot and emit proposals; they cannot mutate shared state.</summary>
public interface IWorldModule
{
    string ModuleId { get; }
    WorldChangeSet Propose(WorldState snapshot, WorldCommand command);
}
public sealed record WorldCommand(string CommandId, string Action,
    IReadOnlyDictionary<string, string> Parameters);
