using System.IO;
using Wandao.UnityRuntime.Persistence;
using UnityEngine;

namespace Wandao.UnityRuntime
{
    /// <summary>Unity-only path adapter; the file store itself remains platform-neutral.</summary>
    public static class UnityPersistentWorldSaveStoreFactory
    {
        public static UnityWorldSaveStore Create()
        {
            var root = Path.Combine(Application.persistentDataPath, "Wandao", "WorldSaves");
            return new UnityWorldSaveStore(root);
        }
    }
}
