# 现有玩法模型盘点与 C# 迁移矩阵

盘点基线：`feature/unity-2-5d-foundation` 当前指向的 Flutter/Dart 原型。此表描述已检查的源码，不把规划文档当成已实现代码。

## 已核对的关键源码

| 领域 | 当前源码 | 已观察到的模型/能力 | 迁移顺序 |
|---|---|---|---|
| 世界事务与土地建设 | `world_transaction_engine.dart`（约 2300 行） | 地块用途、地权类型、建设意图、任务调度意图、技能分配意图、经济管理意图；需继续审计事务提交边界 | P0 |
| 世界时间 | `world_calendar.dart` | 纪元、年/月/日、四季、年龄计算 | P0 |
| 人物 | `character.dart` | 属性、经验、等级、境界、称号、流派、出生绝对日 | P0 |
| 社会人口 | `society_simulation.dart`（约 860 行） | 人物、家庭、角色、技能预算、家庭人口年龄分组、迁徙/分户等行动枚举 | P0 |
| 经济与市场 | `world_economy.dart`（约 1030 行） | 账户、现金、信用额度、库存、买卖订单、租赁、就业、债务相关行动 | P0 |
| 本地持久化 | `game_database.dart`、`core_game_repository.dart` | SQLite schema version 8、人物/势力/世界状态/账本等存档表与事务仓储 | P0 |
| 修行与功法 | `cultivation_system.dart`、`technique_creation.dart` | 修炼、功法、熟练度、顿悟、自创功法原型 | P1 |
| 秘境 | `dungeon.dart`、`dungeon_adventure.dart`、`dungeon_forge.dart` | 秘境状态、阶段探索、奖励和保存/融合规则 | P1 |
| 势力 | `faction.dart`、`faction_progression.dart` | 组织、成员与势力成长规则 | P1 |
| 物品与行囊 | `game_item.dart`、`game_inventory.dart`、`game_inventory_repository.dart` | 物品定义、数量、消耗流水与幂等来源 | P1 |
| 人物关系 | `relationship_system.dart`、`relationship_repository.dart` | 好感、信任、熟悉度、关系阶段和互动历史 | P1 |
| 战斗 | `battle_arena.dart`、`battle_history_repository.dart`、`battle_reward_ledger.dart` | 战斗规则、记录与奖励账本；需专项核验日志可读性与结算原子性 | P1 |
| 地图与区域 | `world_map.dart`、`valley_world_engine.dart` | 区域/地图与河谷州模拟入口 | P2 |
| 建设与工程 | `society_construction.dart`、`world_transaction_engine.dart` | 建筑/项目与世界事务意图；合同、验收、违约流程需逐项核实 | P0/P2 |
| 进度命名 | `progression_names.dart`、`progression_names_repository.dart` | 境界/等级称号命名配置 | P2 |

## 重要实现边界

- `world_transaction_engine.dart` 当前是大型 Dart 文件，不能直接逐行翻译；先拆分事务协议、状态聚合、意图校验、冲突检测、结算器和事件记录。
- `SocietyPerson` 有技能预算和技能分配；家庭目前以人口总数、儿童/成人/老人分组等字段表达，不能将其误报为完整个体出生、死亡、婚配和寿命模型。
- `WorldEconomicAccount` 和 `WorldMarketOrder` 已存在账户与买卖订单数据结构；自动跨区套利、完整撮合/报价优先级、信用风险闭环仍须单独验证。
- `WorldLandParcel` 已出现地块、质量、用途、所有者和地权类型字段；租佃、抵押、地契沿革的完整闭环仍须单独验证。
- SQLite 当前 schema version 为 8。C# 迁移不能直接读取/覆盖旧库；必须定义导出快照、字段映射、版本迁移、校验和回滚。
- 当前仓库没有 Unity `.unity` 场景、`.asmdef` 程序集或 Unity `ProjectSettings`。本分支仍处于迁移准备阶段。

## P0 实施拆分

1. 定义不可变 `WorldSnapshot`、`WorldIntent`、`WorldEvent`、`TransactionResult` 合约。
2. 实现纯 C# 原子事务协调器：校验 → 冲突检测 → 在副本状态结算 → 不变量检查 → 单次提交 → 事件追加。
3. 先迁移日历、人物、家庭/人口、地块、账户/订单的最小状态切片。
4. 建立 Dart golden fixtures；相同输入分别运行旧 Dart 与新 C#，比较状态、账本、事件和拒绝原因。
5. 在事务与存档验证通过前，不接 Unity 场景逻辑。

## 验收

- C# 领域程序集不引用 `UnityEngine`。
- 同一输入与随机种子可复现同一结果。
- 任一意图失败时状态、账本和事件均不发生部分提交。
- 幂等重复提交不会重复扣款、发货、发奖或推进世界日。
- 存档迁移前后关键人物、家庭、地块、订单、账户和事件数量及校验和一致。

## C# 迁移实况（2026-12-05）

新增 `src/Wandao.Domain/IntegratedWorldTransactionEngine.cs`，是从原 Dart `WorldTransactionEngine.execute` 命令分发与状态副本模式直接迁移的第一段可执行 C# 代码，不是仅有接口的空壳。

### 已迁移并有测试覆盖
- 世界状态基础快照：人物、家庭、地区、社会任务、地块、建筑、工程、材料库存、承包方、健康记录、世界事件。
- 人物技能分配：技能枚举、等级上限、技能点预算、人员唯一性。
- 社会任务登记：任务人员与地区校验、任务 ID 冲突、前置依赖、旧式家庭面积转让禁用。
- 土地权属转让：受让家庭地区校验、登记权利人校验、建设占用地块保护。
- 土地用途变更：权属/审批校验、施工预留保护、低地力不得登记为耕地。
- 地块—家庭耕地同步：转让后家庭耕地面积、地力和土地权利状态重算。
- 事务失败回滚：采用本地工作副本；任何后续意图失败，不返回部分状态或事件。

### 地图路由迁移更新（2026-12-05）

已新增纯 C# `WorldMapState`、`WorldMapNode`、`WorldMapRoute` 与 `WorldRouteQuote`：支持地图拓扑校验、双向道路、关闭道路、地形阻力、道路等级、最短通行成本、距离/费用/危险累计与确定性路径重建。跨区运输/迁徙任务登记会计算路线并写入任务的 `RouteCost`、`RouteToll`、`RouteDanger`、`TravelDays`；中间地区城堡/要塞提供危险保护。没有地图或无连通路线时拒绝事务，且依赖原子工作副本保证不产生部分任务/事件。每日运输途中递减、到达后的库存转移和结算仍未迁移。

### 明确尚未迁移（不能宣称完成）
- `ManageEconomy`：账户、订单、债务、租赁、雇佣、财政流水与违约赔偿。
- 建设六类意图：开工、推进、验收、整改、修缮、升级；包括材料/财政扣减、人员精力与经验、合同付款、质量验收。
- 每日结算：社会任务图执行、人口/家庭/粮食/疾病、市场、税收、建筑维护、人口迁徙反馈、跨区账户与就业关系处理。
- 每日运输途中递减、到达后的库存转移与运输费用结算；地图路由静态计算已迁移。
- 自动规划 `WorldAutoPlanner`：方案生成、审批与执行。
- 与 Dart 原实现的 golden fixture 双跑逐字段一致性。

当前 C# 实现对上述未迁移命令明确抛出 `NotSupportedException`，且 `advanceDay=true` 明确拒绝执行，防止出现“表面成功但漏掉每日模拟”的假迁移。

### 下一步迁移顺序
1. 迁移 `SocietyConstructionEngine` 规则与六类建设意图。
2. 迁移 `WorldEconomyEngine`，让工程合同、租赁、债务、市场与财政共享账本。
3. 迁移每日结算与迁徙反馈，之后才开放 `advanceDay=true`。
4. 迁移自动规划，并从 Dart 测试提取 golden fixtures 做双跑对照。
