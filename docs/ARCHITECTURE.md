# 万道项目架构说明

## 1. 正式技术路线

- **客户端与表现层：** Godot 4.7.2 stable（.NET edition）+ C#。
- **目标平台：** Android ARM64 优先，最低 Android API 26；iOS 后续评估。
- **领域内核：** `src/Wandao.Domain`，目标框架 .NET Standard 2.1，不依赖 Godot、Unity、Flutter、文件系统或 UI。
- **基础设施：** `src/Wandao.Infrastructure`，目标框架 .NET 8，负责 JSON 存档、内容哈希、检查点链、文件原子写入、会话服务和初始世界种子。
- **Godot 客户端：** `Godot/`，目标框架 .NET 9，只负责场景、输入、展示、资源与生命周期。

旧 Flutter 原型保留在 `apps/mobile/` 作为迁移参考，不参与正式构建；Flutter CI 已停用。Unity 客户端代码不属于当前 Godot 迁移分支。

## 2. 依赖方向与职责

```text
Godot Presentation
   ├── Wandao.Domain
   └── Wandao.Infrastructure
              └── Wandao.Domain
```

- Domain 不得引用任何引擎程序集、UI、存档实现或平台 API。
- Infrastructure 实现存档接口并承载当前世界会话编排。
- Godot 通过薄适配器调用会话服务，不自行创建第二套世界内核。
- 会话服务用单一异步操作闸门串行化日结、旅行等所有写命令；七日检查点失败后，所有世界写入暂停，直到检查点重试成功。
- `WorldSeedFactory` 放在 Infrastructure，初始世界数据不属于场景脚本。
- 当前会话服务暂时与存档接口同处 Infrastructure，避免过早拆分程序集；当用例规模增长，再把接口和应用服务抽取到独立 `Wandao.Application` 项目。

## 3. 世界事务内核

- `IntegratedWorldKernel` 是集成世界的唯一应用写入入口。
- `WorldTransactionCoordinator<TState>` 是唯一正式状态写入者。
- 普通命令和每日 WorldTick 共用同一原子提交点。
- 模块只读取明确版本的快照，产生局部提案；禁止直接修改其他模块状态或绕过协调器写入。
- 事件只记录已经提交的事实；命令只表达待执行请求。
- 幂等收据、事件、世界状态必须一起提交或一起回滚。
- 失败不得留下部分扣款、重复奖励、半完成日结或不一致的事件记录。

默认日结阶段为十个明确模块：

1. `environment`：天气、季节与环境。
2. `population`：人口身份、家庭、健康与人口变化。
3. `agriculture`：土地、农业与粮食生产。
4. `economy`：市场、订单、价格、债务与财政。
5. `construction`：建设、材料、工期与合同。
6. `governance`：势力治理、政策与公共秩序。
7. `cultivation`：修行、功法与成长。
8. `society`：人物生命周期、家庭关系、就业、医疗和迁徙反馈。
9. `tasks`：任务依赖、人员调度与执行反馈。
10. `travel`：跨地区旅行推进。

阶段顺序和依赖由领域内核统一管理；整日只提交一次。阶段失败时，整日状态、事件和幂等收据全部回滚。

## 4. 存档边界

- 存档周期以游戏内第 7、14、21……日为准，不使用现实时间。
- 检查点采用追加式编号、前序检查点关联和 SHA-256 内容校验。
- 写入先落临时文件，刷新后原子改名。
- 读取最新检查点时验证链、哈希和世界不变量。
- 存档失败与世界日提交结果分开报告；重试存档不能重复推进世界日。
- Godot UI 不负责存档格式、路径规则或检查点策略。

后续仍需补足正式 SchemaVersion/RulesetVersion 迁移策略、损坏存档恢复演练和长周期存档读取性能测试。

## 5. 性能与移动端约束

- 以 6GB RAM 级设备为优化目标，避免将所有人物、日志和地图资源一次性加载到 UI。
- 世界模拟采用单写者事务边界；纯计算阶段只有在基准快照一致且测试证明安全时才并行。
- 地图、人物、建筑与 UI 采用按需加载和只读投影。
- 不以牺牲资源守恒、确定性和存档一致性换取帧率。
- 在真实设备上测量日结耗时、内存峰值、启动时间、存档读写和长时间运行情况，再决定缓存或分区策略。

## 6. CI 与验收

每次相关代码变更至少执行：

1. .NET restore。
2. Domain 与 Infrastructure build。
3. 单元测试和领域不变量测试。
4. Godot C# 项目编译。
5. Godot 资源导入。
6. Android ARM64 APK 导出。
7. APK 包名、签名、最低 API 26、ARM64 ABI 与 ZIP 完整性检查。
8. Artifact 上传。

Android 导出使用 Godot 4.7.2 对应的 Gradle 模板，固定 minSdk 26、targetSdk 36、Build Tools 36.1.0 和 NDK 29.0.14206865。

CI 通过不代表已完成真机验收。Android 安装、启动、后台挂起、进程回收、存档恢复和性能测试必须单独确认。
