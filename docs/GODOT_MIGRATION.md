# Godot 引擎迁移与正式技术路线

## 已确定方向

项目正式采用 Godot 4.7.2 stable（.NET edition）+ C#。Unity 不再是受支持的客户端路线，Unity 客户端工程和专属持久化项目已从当前 Godot 迁移分支移除。

旧 Flutter 原型保留在 `apps/mobile/`，只作为玩法与数据迁移参考；不再新增生产规则，不参与正式构建和交付，Flutter CI 已停用。

## 架构边界

1. **Domain：** 唯一权威世界状态、规则和事务，不依赖游戏引擎。
2. **Infrastructure：** 本地存档、检查点校验、世界会话服务和初始世界种子。
3. **Godot Client：** 场景、渲染、地图、触控输入、UI、动画和资源加载。
4. UI 不得直接修改人物、人口、货币、库存、土地、债务或财政；所有变更经领域命令/事务提交。
5. 每个世界日由统一 tick 管线原子结算；模块只能提出局部变化。
6. Godot 场景脚本不得持有第二份权威世界状态或自行定义社会模拟规则。

## 会话与存档路径

- Godot `WorldSession` 是薄适配器，调用 Infrastructure 的 `WorldSessionService`。
- 会话启动、世界日推进和七日检查点写入均采用异步调用，避免在 Godot 主线程同步等待文件 I/O。
- 初始世界数据由 `WorldSeedFactory` 创建，不再放在 Godot UI/场景脚本中。
- 存档失败必须与已经提交的世界日分开报告；重试检查点不能再次推进世界日。
- 已存在但损坏的检查点必须明确报错，不能静默创建新世界覆盖用户恢复路径。

## Android 构建

- 固定 Godot 4.7.2 stable .NET editor 与对应 export templates。
- Godot 客户端使用 .NET 9；领域程序集保持引擎无关。
- 使用 Java 17、Android Platform 36、Build Tools 36.1.0、NDK 29.0.14206865。
- 采用 Godot 4.7.2 官方 `Mono export template 中的 android_source.zip` 安装 Gradle 模板；启用 Gradle 并设置 `gradle_build/min_sdk=26`，因为预编译 APK 模板不提供该最低版本的可配置保证。
- APK 目标 ARM64、竖屏、包名 `com.wandao.changsheng`、最低 Android API 26。
- CI 使用 debug keystore，仅用于开发测试；公开发行前必须使用受保护的 release keystore。
- APK Artifact 必须通过包名、签名、最低 API、ABI 和文件完整性检查。
- Godot 官方仍将 C# Android 导出标记为实验性支持，必须继续进行真机安装、生命周期和性能验收。

## 当前迁移边界

已具备 Godot C# 工程、统一世界内核接入、跨地区旅行入口、七日检查点适配、领域测试和 Android ARM64 云构建流程。

仍需继续完成：
- 正式场景级自动化测试和可操作的河谷州/青岭州界面。
- 存档 SchemaVersion/RulesetVersion 与旧存档迁移。
- 存档损坏恢复、进程中断和七日检查点失败重试演练。
- 城邑、城防、驻军、补给、维修与围城结算的完整闭环。
- 人口、家庭、就业、地权、市场和财政的长期守恒测试。
- Android 真机启动、挂起/恢复、进程回收和 6GB RAM 设备性能测试。
