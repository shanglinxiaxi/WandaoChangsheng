# 万道长生

一款以 Android 为优先平台、面向离线单机体验的文字类多世界养成 RPG。iOS 暂缓，待 Android 核心循环稳定后再评估。

## 游戏形态

以文字叙事、事件选择、人物成长、资源经营、探索和规则驱动战斗为核心；不包含实时动作战斗。玩家通过行动影响人物、势力与世界状态。

## 核心体验规划

- 多世界、多文明、多流派的原创幻想世界
- 人物成长、功法、装备、技能、关系与势力
- 种植、采集、研究、制造、贸易和资源循环
- 随机秘境探索，以及秘境保留、经营、摧毁和融合
- 文字战斗、组织治理、外交与文明演化
- 离线游玩、本地存档、备份与恢复

## 第一个大型篇章 DLC

**《史海长河·万朝纪元》**：以二十五史相关正史材料为历史研究基础，原创构建“九州史海”世界。玩家可体验从地方生活到时代变局的完整篇章主线。内容围绕人口、土地、粮食、财政、制度、交通、贸易、军事、边疆交流、技术与文化展开。

本篇是常驻大型篇章，属于可选扩展世界；本体基础成长、存档、教程和主线不会被拆入 DLC。详见 [DLC 世界设计与研究规范](docs/HISTORY_DLC_WORLD_DESIGN.md)。

## 技术方向

当前 Android 优先，Flutter + Dart；纯 Dart 领域层负责游戏规则，Flutter 负责竖屏交互，SQLite 提供本地持久化。iOS 暂缓。

## 开发原则

- 从可验证的核心循环开始，再扩展内容规模
- 内容数据驱动，模块通过明确接口联动
- 存档带版本并提供迁移策略
- 历史研究区分史料记载、史学解释、机制抽象与游戏虚构
- 原创角色、剧情、名称、美术与文本；逐项核验开源许可证
- 不把设计文档或 CI 构建成功描述成已完成的游戏功能

## 当前开发情况

当前为 Android 开发原型，已具备人物/势力基础模型、部分 SQLite 持久化、秘境规则原型和新手指南。九州史海尚处于研究与系统设计阶段，未进入可玩实现。人物、势力、主线、世界模拟和 DLC 机制仍需持续完善。

GitHub Actions：分析、测试、Android debug APK 构建与 artifact 上传通过，不代表真实设备安装验收。请查看 [Actions](https://github.com/shanglinxiaxi/WandaoChangsheng/actions) 获取最新构建状态。

## 主要文档

- [产品愿景](docs/PRODUCT_VISION.md)
- [架构说明](docs/ARCHITECTURE.md)
- [本体与 DLC 策略](docs/BASE_GAME_AND_DLC_STRATEGY.md)
- [核心人物与势力架构](docs/CORE_GAMEPLAY_ARCHITECTURE.md)
- [核心玩法逻辑不变量](docs/CORE_GAMEPLAY_LOGIC_INVARIANTS.md)
- [史海长河 DLC 世界设计](docs/HISTORY_DLC_WORLD_DESIGN.md)
