# 万道长生 · Unity 6.3 LTS 工程

Unity 工程根目录就是本目录，锁定编辑器版本 **6000.3.30f1**。

## 当前接入范围

- C# 世界内核：预编译 `Wandao.Domain.dll`（.NET Standard 2.1）
- 存档：独立版本化 DTO、SHA-256 校验、检查点链
- 本地存储：`Application.persistentDataPath/Wandao/WorldSaves`
- 会话：启动优先恢复最新存档；只有无存档时创建初始世界
- 场景：单一 `WorldKernelHost` 通过 `DontDestroyOnLoad` 跨场景持有
- 世界日：第 7、14、21……日自动检查点，支持失败重试
- 旅行：出发、中断、恢复、逐路段抵达
- Android：ARM64、IL2CPP、竖屏、Android 8.0+（minSdk 26）

## 打开 Unity 工程

使用 Unity Hub 打开仓库中的 `Unity` 文件夹，安装 **Unity 6000.3.30f1**。

Android 模块需要同时安装：
1. Android Build Support
2. Android SDK & NDK Tools
3. OpenJDK

Unity 6.3 LTS 的 Android 工具链由 Unity Hub 提供，建议不要混用外部 NDK/JDK 版本。

## 导入领域程序集

本地打开工程前，需要将与当前分支源码匹配的 `Wandao.Domain.dll` 放入 `Assets/Plugins/`。

下载方式：仓库 → Actions → 最新成功的 **Unity Domain CI** → Artifacts → `Wandao.Domain-netstandard2.1`。

Android 云构建工作流会自动从源码构建并复制这个 DLL，不需要手动上传二进制文件。

## 首次打开与生成场景

1. 等待 Package Manager 安装 `com.unity.nuget.newtonsoft-json`。
2. 选择菜单 **Wandao → Create or Repair Bootstrap Scene**，生成启动场景。
3. 场景中会创建初始世界工厂、会话启动器和触屏仪表板。
4. 选择 **Wandao → Build Android APK** 可在本地构建测试 APK。

初始世界包含河谷州、青岭州、人物“沈长生”、家庭和修行档案。只有本地没有检查点时才会创建它；已有存档不会被初始工厂覆盖。

## Android APK 云构建

仓库提供 `.github/workflows/unity-android-apk.yml`，使用 GameCI 在 GitHub 云端构建，不需要本地电脑安装 Unity。

首次云构建前，需要在 GitHub 仓库 Settings → Secrets and variables → Actions 添加 Unity 授权信息：
- `UNITY_LICENSE`：Unity Personal/Professional 的 .ulf 文件内容
- `UNITY_EMAIL`：Unity 账号邮箱
- `UNITY_PASSWORD`：Unity 账号密码

不要把授权文件、账号密码或 keystore 提交到仓库。第一版使用 Unity Debug 签名，只用于个人设备测试；正式发布前再单独配置自己的签名密钥。

添加 Secrets 后，在 Actions 中运行 **Unity Android APK**。成功后下载 Artifact：
`WandaoChangsheng-Android-ARM64-APK`。

## 第一版 APK 验收

- 首次启动能显示第 1 日和初始人物/家庭/地区/修行数据
- 点击“推进一日”只推进一个游戏日
- 点击“启程前往青岭州”能建立旅行记录
- 旅行可中断、恢复，并随世界日推进
- 第 7、14、21 日自动生成检查点
- 强制关闭并重启后恢复最近检查点，不重新创建人物
- 旧档损坏或格式不支持时明确报错，不静默覆盖

## 已知边界

当前触屏界面是第一版运行验收面板，不是最终美术/UI。Unity Editor 和 Android IL2CPP 的真实构建仍需通过本仓库的云构建工作流验证；.NET 领域测试通过不能替代 Unity Player 构建验证。
