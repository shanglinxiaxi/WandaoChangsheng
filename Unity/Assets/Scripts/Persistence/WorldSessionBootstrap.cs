using System;
using Wandao.Domain;
using Wandao.UnityRuntime.Persistence;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>
    /// A scene-level composition root. Assign a WorldFactoryBehaviour in the Inspector.
    /// Existing hosts are reused; a new world is created only when no checkpoint exists.
    /// </summary>
    public sealed class WorldSessionBootstrap : MonoBehaviour
    {
        [SerializeField] private MonoBehaviour worldFactoryComponent;

        private void Start()
        {
            var factory = worldFactoryComponent as IWorldFactory;
            if (factory == null)
                throw new InvalidOperationException("WorldSessionBootstrap 需要一个实现 IWorldFactory 的组件");

            var host = WorldKernelHost.CreatePersistentHost();
            if (host.IsReady) return;

            var store = new UnityWorldSaveStore();
            host.InitializeFromStore(store, factory.CreateInitialWorld);
            Debug.Log("万道长生世界会话已就绪，游戏日：" + host.ReadWorldState().Society.Day);
        }
    }

    public interface IWorldFactory
    {
        IntegratedWorldState CreateInitialWorld();
    }
}
