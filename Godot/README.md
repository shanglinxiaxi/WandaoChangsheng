# 万道长生 · Godot 客户端

- 引擎：Godot 4.7.2 stable（.NET edition）
- 运行时：C# / .NET 9
- 目标：Android ARM64，竖屏，最低 Android API 26
- 渲染：GL Compatibility，优先覆盖中端移动设备

## 架构边界

- `src/Wandao.Domain`：唯一权威世界状态、事务与规则内核；保持引擎无关。
- `src/Wandao.Infrastructure`：本地 JSON 存档、校验、世界会话服务和初始世界种子。
- `Godot/`：只负责场景、渲染、地图、触控输入、UI、动画和资源加载。
- `WorldSession` 是薄客户端适配器；会话启动、日结与检查点写入委托给 `WorldSessionService`。
- `WorldSeedFactory` 提供确定性初始世界，不在场景脚本中维护世界规则。
- 会话服务串行化所有世界写命令；七日存档失败时暂停后续写入，避免检查点遗漏或保存状态与版本不一致。
- `project.godot` 显式绑定 `dotnet/project/assembly_name=WandaoChangsheng.Godot` 与 `WandaoChangsheng.Godot.csproj`。
- UI 不得直接修改人物、人口、货币、库存、土地、债务或财政；所有变更经领域命令/事务提交。

当前会话服务暂时与存档接口同处 Infrastructure 项目，避免过早增加项目数量；当应用用例明显增长时，再抽取独立 Application 程序集。

## Android 构建

GitHub Actions 工作流：**Godot Android APK**。

使用 Godot 4.7.2 对应的官方 `Mono export template 中的 android_source.zip` 安装 Gradle 模板。由于预编译 APK 模板不能通过普通 preset 字段可靠地提高 minSdk，正式导出启用 Gradle，并显式设置 `gradle_build/min_sdk=26`。工具链检查 Java 17、Android Platform 36、Build Tools 36.1.0、NDK 29.0.14206865。APK 必须从 Manifest 实测包名、minSdk 26、签名和 ARM64 ABI 后才上传 Artifact。

## 当前验证边界

领域规则测试和 Godot C# 工程编译是代码门槛，不等同于真机验收。Godot 官方仍将 C# Android 导出标注为实验性支持；需要继续验证 Android 安装启动、应用挂起/恢复、进程被系统回收后的存档恢复、长时间运行和中端设备性能。

当前主场景是世界内核接入用的功能验证界面，不代表最终美术和完整玩法 UI。
