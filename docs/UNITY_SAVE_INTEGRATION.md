> **历史资料 / 非当前实施方案**
>
> 本文档形成于 Unity 客户端路线阶段，保留用于追溯历史设计决策。Unity 路线已废弃，本文中的引擎接入、构建和路径指引不得作为当前实施依据。当前权威技术路线以 [架构说明](ARCHITECTURE.md) 和 [Godot 迁移方案](GODOT_MIGRATION.md) 为准。
>
# Unity 世界会话与存档接入

## 本次实现边界

本分支增加 `WorldSessionService`，作为 Unity 应用层与唯一权威世界内核之间的会话边界：

- 新游戏通过 `WorldSessionService.StartNew` 创建会话。
- 继续游戏通过 `WorldSessionService.LoadLatestAsync` 读取最新有效检查点。
- Unity 页面只读取 `Kernel.ReadSnapshot()` / `Kernel.State` 的领域数据，不把人物、人口、经济或地区状态复制成第二份权威状态。
- 每次游戏日推进必须调用统一内核；只有 `RunWorldTick` 原子提交成功后，才尝试存档。
- 第 7、14、21……个游戏日生成检查点，不按现实时间计时。
- 存档失败与世界日结算结果分开报告；UI 不得把已提交的世界日伪报为回滚。失败后可调用 `RetryCheckpointAsync` 重试，不重复推进世界。
- 载入后内存内核的 Revision 从零开始，因此会话层保留检查点 Revision 偏移，保证后续检查点链严格递增。
- 只暴露最新检查点恢复入口，不提供历史回档接口。

## Unity 客户端接线约定

Unity 的启动流程应当是：

1. 使用平台持久化目录构造存储适配器。
2. 若已有存档，等待 `LoadLatestAsync` 成功后再开放世界操作；若没有存档，创建初始世界并启动新会话。
3. 页面通过应用服务发出命令，禁止 UI、Prefab、MonoBehaviour 或 Scene 自行修改领域数据。
4. 世界日推进完成后刷新视图；第七日检查点成功后再显示“已保存”。
5. 退出或切换场景时不销毁权威世界状态；场景只负责展示和输入。

Unity 适配层的文件系统根目录应由 Unity 提供的 `Application.persistentDataPath` 注入，不得在领域层硬编码平台路径。Unity API 只能在 Unity 主线程调用；存档文件 I/O 可由基础设施异步执行。

## 必须先解决的运行时兼容门槛

Unity 6 LTS 兼容目标已确定：

- Unity API Compatibility Level：`.NET Standard 2.1`（Unity 6 默认配置）。
- Unity 6 Roslyn 编译器语言版本为 C# 9.0；本项目领域程序集由 .NET SDK 单独编译，Unity 侧通过预编译托管程序集引用，不在 Unity 工程中直接编译 C# 12 源码。
- `Wandao.Domain` 已迁移为 `.NET Standard 2.1`，并将 Unity 不支持的 `ArgumentNullException.ThrowIfNull` 替换为标准空值校验。
- 领域层 record 只用于领域值对象，不交给 Unity 原生序列化器序列化；Unity 存档必须使用独立、显式、版本化 DTO。
- `Wandao.Infrastructure` 暂时保留 `.NET 8`，其中 JSON 文件实现不作为 Unity 插件加载；后续将建立 Unity 平台存储实现。

本次迁移增加 `.NET Standard 2.1` 编译 CI 门槛，并继续运行现有 .NET 集成测试。这只证明领域程序集符合目标 API 配置的编译要求，不等于已在 Unity Editor 或 Android Player 中完成实际集成。下一步：

1. 在 CI 中编译 `netstandard2.1` 领域程序集，并运行现有 .NET 集成测试。
2. 建立 Unity 专用运行时桥接和 Unity 平台文件存储，路径注入 `Application.persistentDataPath`。
3. 采用显式存档 DTO，避免依赖 Unity 原生序列化器处理 record、字典或复杂集合。
4. 在 Unity Editor 中完成程序集导入、启动/读取/保存验证。
5. 接入场景导航和旅行页面；场景加载不能创建新人物或重置世界。

## 验收不变量

- 存档恢复后人物、家庭、人口、地区、经济账本、事件、任务和旅行状态保持原 ID 与状态。
- 同一检查点重复保存是幂等操作，不产生第二个分叉。
- 非第七日不产生自动检查点。
- 存档损坏、校验失败或迁移失败时，不覆盖最后一个有效检查点。
- 存档恢复不会触发转生、散功、重修或任何人物成长结算。
- 旅行与跨页面切换只改变视图/导航状态；人物位置变化只能由领域命令提交。
- 七日检查点保存的是整个世界状态，而非只保存主角资料。

## 技术依据

采用显式、最小化、版本化的数据结构，并避免将权威状态重复存入场景对象。参照 Unity 官方序列化建议：
https://docs.unity.cn/Manual/script-serialization-best-practices.html


## Unity 6 领域程序集桥接增量

- 领域项目目标框架已调整为 `.NET Standard 2.1`，并增加 CI 显式兼容构建。
- CI 将发布 `Wandao.Domain.dll` artifact，供 Unity 项目放入 `Assets/Plugins/`。
- `Unity/Assets/Scripts/WorldKernelHost.cs` 提供 Unity 6 场景宿主：单例内核、`DontDestroyOnLoad` 跨场景保留、快照读取、统一命令提交、单日推进。
- `Unity/Assets/Scripts/Wandao.Unity.Runtime.asmdef` 隔离 Unity 运行时代码。
- Unity 接入步骤见 `Unity/README.md`。

注意：领域程序集的 .NET Standard 2.1 编译与 .NET 集成测试可以由 CI 验证；Unity Editor/Android Player 的实际导入编译仍需在 Unity 6 工程中验证。本仓库目前尚无完整 Unity 工程文件。
