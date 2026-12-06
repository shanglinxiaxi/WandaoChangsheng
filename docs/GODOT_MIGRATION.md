# Godot 引擎迁移与正式技术路线

## 已确定方向

项目正式采用 Godot 4.7.2 stable（.NET edition）+ C#。Unity 不再是受支持的客户端路线，Unity 客户端实现已从当前开发分支移除。旧实现不参与构建、测试或产品交付。

## 架构边界

1. Domain：唯一权威世界状态和规则，纯 .NET，不依赖 Godot。
2. Infrastructure：平台无关的本地存档、版本校验、会话服务。
3. Godot Client：场景、渲染、地图、交互、UI、动画。
4. UI 不得直接修改人物、人口、货币、库存、土地、债务或财政；所有变更经领域命令/事务提交。
5. 每个世界日由统一 tick 管线原子结算；模块只能提交局部变化意图。

## 已完成迁移工作

- Godot 4.7.2 .NET 客户端工程和 Android ARM64 导出预设已建立。
- Godot 通过独立 C# 领域内核与基础设施层工作。
- WorldSession 已改用引擎无关的 JsonWorldSaveStore，不再引用 Unity 命名空间或程序集。
- Godot 主场景接入 IntegratedWorldKernel、跨地区旅行和七日检查点存档。
- Unity 客户端源码、专属持久化项目、专属测试和 Unity 命名的 CI 工作流已从当前开发分支移除。

## 构建与验收

- 固定 Godot 4.7.2 stable。
- 使用 Godot .NET SDK、.NET 9、Java 17 和 Android SDK。
- GitHub Actions 执行领域测试、Godot C# 编译、资源导入和 ARM64 debug APK 导出。
- APK Artifact 必须完成包名、签名、最低 API 26、ARM64 ABI 校验。
- 真实 APK artifact 出现前，不宣称 Android 构建成功。
- Godot C# Android 导出仍需单独验证并进行真机生命周期、性能和存档恢复测试。

## 后续阶段

### G2：可操作垂直切片
- 河谷州/青岭州地图和地区切换。
- 人物、家庭、人口、工作、土地、市场、财政面板。
- 一日推进由领域内核结算，UI 只展示结果。

### G3：主要玩法与美术
- 修行、势力、任务、建筑、市场、关系、探索。
- 中文地名、人名与可自定义名称。
- 2.5D 等距/斜俯视世界表现。

### G4：长期稳定性
- 七日存档、重启恢复、损坏检测和旧存档迁移。
- 连续运行与人口/资产/经济账本守恒测试。
- Android 真机性能、生命周期和存档验收。
