using System;
using Wandao.Domain;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>
    /// A scene-level composition root. Assign a WorldFactoryBehaviour in the Inspector.
    /// Existing hosts are reused; a new world is created only when no checkpoint exists.
    /// </summary>
    public sealed class WorldSessionBootstrap : MonoBehaviour
    {
        public static string LastError { get; private set; }
        [SerializeField] private MonoBehaviour worldFactoryComponent;

        private void Start()
        {
            try
            {
                var factory = worldFactoryComponent as IWorldFactory;
                if (factory == null)
                    throw new InvalidOperationException("WorldSessionBootstrap 需要一个实现 IWorldFactory 的组件");

                var host = WorldKernelHost.CreatePersistentHost();
                if (host.IsReady) return;

                var store = UnityPersistentWorldSaveStoreFactory.Create();
                host.InitializeFromStore(store, factory.CreateInitialWorld);
                LastError = null;
                Debug.Log("万道长生世界会话已就绪，游戏日：" + host.ReadWorldState().Society.Day);
            }
            catch (Exception exception)
            {
                LastError = exception.Message;
                Debug.LogException(exception);
            }
        }
    }

    public interface IWorldFactory
    {
        IntegratedWorldState CreateInitialWorld();
    }
}
