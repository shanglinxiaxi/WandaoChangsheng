# Unity 6 LTS 接入说明

## 当前阶段：领域内核调用桥接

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

### 3. 场景启动与跨页面状态

由应用组合根在启动时创建或恢复 `IntegratedWorldState`，然后：

```csharp
var host = WorldKernelHost.CreatePersistentHost();
host.Initialize(initialWorldState);
```

后续所有场景通过 `WorldKernelHost.Instance` 读取快照或提交领域命令。不要在每个 Scene 中 new 一个内核，也不要把 `IntegratedWorldState` 拆成各页面自己的权威副本。

`WorldKernelHost` 使用 `DontDestroyOnLoad` 跨 Scene 保持同一内核实例。场景销毁只销毁视图，不销毁世界会话。

### 4. 推进世界日

```csharp
var result = WorldKernelHost.Instance.AdvanceOneDay();
if (!result.Committed)
{
    Debug.LogError(result.RejectionReason);
}
```

该入口调用领域内核唯一的九阶段日结算管线。失败时不会发布部分阶段结果。世界状态仍由领域内核校验和提交。

### 5. 当前尚未声称完成的部分

- 本仓库当前没有完整 Unity Editor 工程（ProjectSettings、Packages、Scenes），因此尚未运行 Unity Editor 编译或 Android Player 构建。
- Unity 平台存储、版本化存档 DTO、启动时自动读取、七日检查点 Unity 适配尚待下一阶段。
- 跨地区旅行命令与存档往返测试尚待接入。
- `WorldKernelHost.Initialize` 必须由后续存档/新世界组合根调用；未注入初始世界前不会隐式创建空世界。

## 序列化原则

Unity 原生序列化不负责直接序列化领域 record。场景对象只序列化表现配置；世界持久化使用独立、显式、版本化的 DTO，并由平台存储适配器负责转换。这样避免把 Unity 场景生命周期、Inspector 序列化规则或 GameObject 引用变成世界存档格式。
