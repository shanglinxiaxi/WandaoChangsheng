using System;
using Wandao.Domain;

namespace Wandao.UnityRuntime.Persistence
{
    /// <summary>
    /// Stable outer save contract. The domain payload is deliberately opaque to Unity scene
    /// serialization; formatVersion governs envelope migrations and domainSchemaVersion governs
    /// the serialized IntegratedWorldState contract.
    /// </summary>
    [Serializable]
    public sealed class WorldSaveEnvelopeDto
    {
        public int formatVersion = CurrentFormatVersion;
        public int domainSchemaVersion;
        public string checkpointId;
        public int worldDay;
        public long worldRevision;
        public long sequence;
        public string previousCheckpointId;
        public string stateSha256;
        public string statePayload;

        public const int CurrentFormatVersion = 1;
    }

    public sealed class WorldSaveLoadResult
    {
        public readonly WorldSaveCheckpoint Checkpoint;
        public readonly IntegratedWorldState State;

        public WorldSaveLoadResult(WorldSaveCheckpoint checkpoint, IntegratedWorldState state)
        {
            Checkpoint = checkpoint ?? throw new ArgumentNullException(nameof(checkpoint));
            State = state ?? throw new ArgumentNullException(nameof(state));
        }
    }
}
