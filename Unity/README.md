# Unity 6 LTS 接入说明

## 当前阶段：领域内核、持久化与会话启动

本目录包含 Unity 侧持久化适配器。存档根目录固定为 `Application.persistentDataPath/Wandao/WorldSaves`。

本目录提供 Unity 6 场景侧的最小运行时桥接。它只持有一个 `IntegratedWorldKernel` 实例，不复制人物、家庭、地区、经济或任务状态。

### 1. Unity 项目设置

在 Unity 6 LTS 项目中：

1. 打开 **Edit → Project Settings → Player → Other Settings → Configuration**。
2. 将 **Api Compatibility Level** 设置为 **.NET Standard 2.1**。
3. 保持默认 Mono/IL2CPP 后端设置，后续在目标平台分别验证。

### 2. 导入领域程序集

1. 打开仓库 GitHub Actions 的 **Unity Domain CI** 最新成功运行。
2. 下载名为 `Wandao.Domain-netstandard2.1` 的 artifact。
3. 将其中的 `Wandao.Domain.dll` 放入 Unity 项目的 `Assets/Plugins/`。
4. 将本目录下 `Assets/Scripts/` 的内容复制到 Unity 项目的 `Assets/Wandao/Scripts/`。

领域 DLL 目标为 .NET Standard 2.1；Unity 项目不应直接编译仓库中的 C# 12 领域源码。Unity 场景脚本使用 Unity 6 支持的 C# 9 语法调用预编译程序集。

### 3. 存档依赖

在 Unity Package Manager 中安装 `com.unity.nuget.newtonsoft-json`（建议使用 Unity 6 可用的 3.x 稳定版本）。该包为复杂领域对象提供 JSON 序列化，并包含面向 AOT 平台的构建支持。不要同时安装其他 Newtonsoft.Json for Unity 分叉包。

将 `Unity/Assets/link.xml` 一并复制到项目 `Assets/`，以避免 IL2CPP/Managed Stripping 删除反射序列化所需类型。

### 4. 场景启动与跨页面状态

在首个启动场景挂载 `WorldSessionBootstrap`，并将实现 `IWorldFactory` 的 `MonoBehaviour` 拖入 `worldFactoryComponent`。启动逻辑会先检查本地检查点：有存档则验证并恢复最新存档；只有完全没有检查点时才调用工厂创建新世界。损坏或版本不支持的存档会明确报错，不会静默覆盖成新世界。

如由自定义组合根启动，也可以直接调用：

```csharp
var host = WorldKernelHost.CreatePersistentHost();
host.Initialize(initialWorldState); // 仅适用于调用方已创建/恢复状态的组合根

// 自动恢复或首次创建：
host.InitializeFromStore(new UnityWorldSaveStore(), worldFactory.CreateInitialWorld);
```

后续所有场景通过 `WorldKernelHost.Instance` 读取快照或提交领域命令。不要在每个 Scene 中 new 一个内核，也不要把 `IntegratedWorldState` 拆成各页面自己的权威副本。

`WorldKernelHost` 使用 `DontDestroyOnLoad` 跨 Scene 保持同一内核实例。场景销毁只销毁视图，不销毁世界会话。

### 5. 推进世界日与七日检查点

```csharp
var result = WorldKernelHost.Instance.AdvanceOneDay();
if (!result.Committed)
{
    Debug.LogError(result.RejectionReason);
}
```

该入口调用领域内核唯一的十阶段日结算管线（包含旅行进度结算）。第 7、14、21……日提交成功后自动保存。存档失败不会回滚已提交的世界日；`LastCheckpointError` 暴露失败原因，`RetryCheckpoint()` 只重试当前日存档，不会重复推进世界。

### 6. 当前尚未声称完成的部分

- 本仓库当前没有完整 Unity Editor 工程（ProjectSettings、Packages、Scenes），因此尚未运行 Unity Editor 编译或 Android Player 构建。
- 当前存档外层 DTO 为格式版本 1，包含领域 Schema 版本、世界日、修订号、检查点链元数据、完整状态 JSON 载荷和 SHA-256。领域载荷序列化使用 Newtonsoft.Json；升级领域模型时必须增加明确迁移，不得直接忽略旧档。
- 跨地区旅行已作为独立世界状态接入：保存同行人员、路线节点、当前抵达节点、剩余路段天数和旅行状态；提供出发、中断、恢复、取消命令，世界日结算推进路段并在抵达时更新人物地区。旅行中和中断中的人员不会被重复分派日常任务。
- 仓库尚无完整 Unity Editor 工程，因此 Unity Editor 编译、Android IL2CPP 构建和真实设备文件读写尚未验证。

## 序列化原则

Unity 原生序列化不负责直接序列化领域 record。场景对象只序列化表现配置；世界持久化使用独立、显式、版本化的 DTO，并由平台存储适配器负责转换。这样避免把 Unity 场景生命周期、Inspector 序列化规则或 GameObject 引用变成世界存档格式。
