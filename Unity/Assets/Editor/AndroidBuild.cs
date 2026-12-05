using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using Wandao.UnityRuntime;

namespace Wandao.Unity.Editor
{
    /// <summary>
    /// Reproducible Android APK entry point for GameCI and local Unity Editor builds.
    /// The bootstrap scene is generated from source so no hand-authored scene YAML is required.
    /// </summary>
    public static class AndroidBuild
    {
        private const string ScenePath = "Assets/Scenes/WorldBootstrap.unity";
        private const string OutputPath = "build/Android/WandaoChangsheng.apk";

        [MenuItem("Wandao/Create or Repair Bootstrap Scene")]
        public static void CreateOrRepairBootstrapScene()
        {
            BuildBootstrapScene();
            Debug.Log("万道长生启动场景已生成：" + ScenePath);
        }

        [MenuItem("Wandao/Build Android APK")]
        public static void PerformBuild()
        {
            BuildBootstrapScene();
            EditorUserBuildSettings.SwitchActiveBuildTarget(
                BuildTargetGroup.Android, BuildTarget.Android);
            EditorUserBuildSettings.buildAppBundle = false;
            EditorUserBuildSettings.exportAsGoogleAndroidProject = false;

            PlayerSettings.companyName = "Wandao Studio";
            PlayerSettings.productName = "万道长生";
            PlayerSettings.applicationIdentifier = "com.wandao.changsheng";
            PlayerSettings.bundleVersion = "0.1.0";
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.Portrait;
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel26;
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.Android.androidIsGame = true;
            PlayerSettings.Android.useCustomKeystore = false;
            PlayerSettings.SetScriptingBackend(
                NamedBuildTarget.Android,
                ScriptingImplementation.IL2CPP);
            PlayerSettings.SetManagedStrippingLevel(
                UnityEditor.Build.NamedBuildTarget.Android,
                ManagedStrippingLevel.Low);

            var projectRoot = Directory.GetParent(Application.dataPath).FullName;
            var output = Path.GetFullPath(Path.Combine(projectRoot, OutputPath));
            Directory.CreateDirectory(Path.GetDirectoryName(output));

            var options = new BuildPlayerOptions
            {
                scenes = new[] { ScenePath },
                locationPathName = output,
                target = BuildTarget.Android,
                options = BuildOptions.Development
            };

            var report = BuildPipeline.BuildPlayer(options);
            if (report.summary.result != BuildResult.Succeeded)
                throw new BuildFailedException(
                    "Android APK 构建失败，结果：" + report.summary.result +
                    "，错误数：" + report.summary.totalErrors);

            Debug.Log("Android APK 构建成功：" + output +
                "，大小：" + report.summary.totalSize + " bytes");
        }

        private static void BuildBootstrapScene()
        {
            var sceneDirectory = "Assets/Scenes";
            if (!AssetDatabase.IsValidFolder(sceneDirectory))
                AssetDatabase.CreateFolder("Assets", "Scenes");

            var scene = EditorSceneManager.NewScene(
                NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var factoryObject = new GameObject("DefaultWorldFactory");
            var factory = factoryObject.AddComponent<DefaultWorldFactory>();

            var bootstrapObject = new GameObject("WorldSessionBootstrap");
            var bootstrap = bootstrapObject.AddComponent<WorldSessionBootstrap>();
            var serialized = new SerializedObject(bootstrap);
            serialized.FindProperty("worldFactoryComponent").objectReferenceValue = factory;
            serialized.ApplyModifiedPropertiesWithoutUndo();

            var dashboardObject = new GameObject("WorldDashboard");
            dashboardObject.AddComponent<WorldDashboard>();

            EditorSceneManager.SaveScene(scene, ScenePath);
            EditorBuildSettings.scenes = new[]
            {
                new EditorBuildSettingsScene(ScenePath, true)
            };
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
        }
    }
}
