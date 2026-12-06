# 万道长生 · Godot 客户端

- 引擎：Godot 4.7.2 stable（.NET edition）
- 运行时：C# / .NET 9
- 目标：Android ARM64，竖屏，最低 Android API 26
- 渲染：GL Compatibility，优先覆盖中端移动设备

## 架构

- `src/Wandao.Domain` 是唯一权威世界模拟与规则内核，保持引擎无关。
- `src/Wandao.Infrastructure` 提供本地 JSON 存档和应用层服务，不依赖游戏引擎。
- Godot 负责场景、渲染、触控输入、导航和表现层。
- 人口、家庭、经济、土地、修行、势力和世界日结算规则不得写入场景脚本。
- 存档版本与世界状态独立于 Godot 节点生命周期。

## Android 构建

GitHub Actions 工作流：**Godot Android APK**。

工作流安装 Godot 4.7.2 .NET 导出模板、.NET 9、Java 17 和 Android SDK，执行领域测试、编译 Godot C# 项目并导出 ARM64 APK。只有 APK Artifact 上传且包名、签名、最低 API 和 ABI 校验全部通过，才算构建成功。

## 当前验证边界

Godot C# Android 导出仍需以实际云构建和真机验证为准。当前主场景已接入统一 `IntegratedWorldKernel`、跨地区旅行和七日检查点存档；仍需继续补充场景级自动化测试、存档恢复测试和 Android 真机生命周期验证。
