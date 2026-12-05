using System;
using System.Globalization;
using Wandao.Domain;
using Wandao.UnityRuntime.Persistence;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>
    /// Scene-persistent owner of the single authoritative C# world kernel.
    /// Unity scenes read snapshots and submit domain commands; they never own world state.
    /// </summary>
    public sealed class WorldKernelHost : MonoBehaviour
    {
        public static WorldKernelHost Instance { get; private set; }

        private IntegratedWorldKernel _kernel;
        private UnityWorldSaveStore _saveStore;
        private long _revisionBase;

        public string LastCheckpointError { get; private set; }

        public long PersistedRevision
        {
            get { EnsureReady(); return checked(_revisionBase + _kernel.Revision); }
        }

        public bool IsReady
        {
            get { return _kernel != null; }
        }

        public long Revision
        {
            get
            {
                EnsureReady();
                return _kernel.Revision;
            }
        }

        public IntegratedWorldState ReadWorldState()
        {
            EnsureReady();
            return _kernel.ReadSnapshot().State;
        }

        public WorldKernelSnapshot<IntegratedWorldState> ReadSnapshot()
        {
            EnsureReady();
            return _kernel.ReadSnapshot();
        }

        /// <summary>
        /// Inject a newly-created or restored world exactly once after the app composition root
        /// has built/loaded it. The host deliberately does not create a second world implicitly.
        /// </summary>
        public void Initialize(IntegratedWorldState initialState)
        {
            if (initialState == null)
                throw new ArgumentNullException(nameof(initialState));
            if (_kernel != null)
                throw new InvalidOperationException("World kernel is already initialized.");

            _kernel = new IntegratedWorldKernel(initialState);
            _revisionBase = 0;
        }

        /// <summary>
        /// Restores the latest verified checkpoint. The factory is called only when the store
        /// contains no checkpoints; corrupt or unsupported saves fail closed instead of starting
        /// a replacement world over the user's data.
        /// </summary>
        public void InitializeFromStore(UnityWorldSaveStore store, Func<IntegratedWorldState> createNewWorld)
        {
            if (store == null) throw new ArgumentNullException(nameof(store));
            if (createNewWorld == null) throw new ArgumentNullException(nameof(createNewWorld));
            if (_kernel != null) throw new InvalidOperationException("World kernel is already initialized.");

            IntegratedWorldState state;
            if (store.HasAnyCheckpoints)
            {
                var archive = store.LoadLatest();
                state = archive.State;
                _revisionBase = archive.Checkpoint.WorldRevision;
            }
            else
            {
                state = createNewWorld();
                if (state == null) throw new InvalidOperationException("新世界工厂返回了空状态。");
                _revisionBase = 0;
            }
            _saveStore = store;
            _kernel = new IntegratedWorldKernel(state);
        }

        /// <summary>Retries the current seven-day checkpoint without advancing another world day.</summary>
        public WorldSaveCheckpoint RetryCheckpoint()
        {
            EnsureReady();
            if (_saveStore == null) throw new InvalidOperationException("当前会话没有配置存档适配器。");
            var day = new WorldDay(_kernel.State.Society.Day);
            if (!WorldSaveSchedule.IsCheckpointDay(day)) return null;
            var checkpoint = _saveStore.SaveIfDue(_kernel.State, PersistedRevision);
            LastCheckpointError = null;
            return checkpoint;
        }

        /// <summary>Advance exactly one in-game day through the canonical atomic tick pipeline.</summary>
        public WorldKernelResult<IntegratedWorldState> AdvanceOneDay()
        {
            EnsureReady();
            var snapshot = _kernel.ReadSnapshot();
            var nextDay = new WorldDay(snapshot.State.Society.Day + 1);
            var tickId = "unity-world-day:" + nextDay.Value.ToString(CultureInfo.InvariantCulture);
            var result = _kernel.RunWorldTick(tickId, snapshot.Revision, nextDay);
            if (result.Committed && _saveStore != null && WorldSaveSchedule.IsCheckpointDay(nextDay))
            {
                try
                {
                    _saveStore.SaveIfDue(result.State, PersistedRevision);
                    LastCheckpointError = null;
                }
                catch (Exception exception)
                {
                    // The day is already committed. Surface the persistence failure and retry
                    // the same snapshot later; never re-run the world tick to repair a save.
                    LastCheckpointError = exception.Message;
                }
            }
            return result;
        }

        /// <summary>
        /// Explicitly submit a domain intent batch. UI code must not mutate state records directly.
        /// </summary>
        public WorldKernelResult<IntegratedWorldState> StartTravel(
            string transactionId, string travelId, System.Collections.Generic.IReadOnlyList<string> actorIds,
            string originRegionId, string destinationRegionId)
        {
            EnsureReady();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.StartTravel(transactionId, snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day), travelId, actorIds,
                originRegionId, destinationRegionId);
        }

        public WorldKernelResult<IntegratedWorldState> InterruptTravel(
            string transactionId, string travelId, string reason)
        {
            EnsureReady();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.InterruptTravel(transactionId, snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day), travelId, reason);
        }

        public WorldKernelResult<IntegratedWorldState> ResumeTravel(string transactionId, string travelId)
        {
            EnsureReady();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.ResumeTravel(transactionId, snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day), travelId);
        }

        public WorldKernelResult<IntegratedWorldState> CancelTravel(string transactionId, string travelId)
        {
            EnsureReady();
            var snapshot = _kernel.ReadSnapshot();
            return _kernel.CancelTravel(transactionId, snapshot.Revision,
                new WorldDay(snapshot.State.Society.Day), travelId);
        }

        public WorldKernelResult<IntegratedWorldState> CommitIntents(
            string transactionId,
            WorldDay day,
            System.Collections.Generic.IReadOnlyList<DomainWorldIntent> intents)
        {
            EnsureReady();
            return _kernel.CommitIntents(transactionId, _kernel.Revision, day, intents);
        }

        public static WorldKernelHost CreatePersistentHost()
        {
            if (Instance != null)
                return Instance;

            var hostObject = new GameObject("WandaoWorldKernelHost");
            return hostObject.AddComponent<WorldKernelHost>();
        }

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(gameObject);
                return;
            }

            Instance = this;
            DontDestroyOnLoad(gameObject);
        }

        private void OnDestroy()
        {
            if (Instance == this)
                Instance = null;
        }

        private void EnsureReady()
        {
            if (_kernel == null)
                throw new InvalidOperationException(
                    "World kernel is not initialized. Load or create the world before opening gameplay scenes.");
        }
    }
}
