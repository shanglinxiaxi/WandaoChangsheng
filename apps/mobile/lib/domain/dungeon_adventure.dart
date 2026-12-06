import 'dungeon.dart';
import 'character.dart';

enum DungeonEncounterType { discovery, guardian, insight, treasure, boss }

class DungeonExploration {
  const DungeonExploration({
    required this.dungeon,
    required this.stage,
    required this.encounter,
    required this.success,
    required this.summary,
    this.rewardItemId,
    this.rewardQuantity = 0,
  });
  final Dungeon dungeon;
  final int stage;
  final DungeonEncounterType encounter;
  final bool success;
  final String summary;
  final String? rewardItemId;
  final int rewardQuantity;
}

class DungeonAdventureEngine {
  const DungeonAdventureEngine();

  Dungeon enter(Dungeon dungeon) {
    if (dungeon.disposition == DungeonDisposition.destroyed ||
        dungeon.disposition == DungeonDisposition.consumed) {
      throw StateError('此秘境已毁坏或被融合消耗，无法进入');
    }
    return dungeon.copyWith(entered: true);
  }

  DungeonExploration exploreNext({
    required Dungeon dungeon,
    required PlayerCharacter player,
    required int roll,
  }) {
    if (!dungeon.entered) throw StateError('尚未进入秘境');
    if (dungeon.bossDefeated) throw StateError('秘境核心已被攻克，可以结算离开');
    if (roll < 0 || roll >= 100) throw ArgumentError.value(roll, 'roll');
    final stage = dungeon.exploredStages + 1;
    if (stage > 5) throw StateError('秘境探索已到尽头');

    final power = player.effectiveAttributes.attack * 2 +
        player.effectiveAttributes.defense +
        player.effectiveAttributes.spirit +
        player.effectiveAttributes.speed +
        player.effectiveAttributes.vitality ~/ 2;
    final difficulty = dungeon.danger * 12 + stage * 8;
    final chance = (35 + power - difficulty).clamp(10, 95).toInt();

    late DungeonEncounterType encounter;
    late bool success;
    late String summary;
    String? reward;
    var quantity = 0;
    var bossDefeated = false;

    switch (stage) {
      case 1:
        encounter = DungeonEncounterType.discovery;
        success = true;
        reward = 'research_material';
        quantity = 1;
        summary = '你发现一处灵植生长地，采得研究材料。';
        break;
      case 2:
        encounter = DungeonEncounterType.guardian;
        success = roll < chance;
        if (success) {
          reward = 'spirit_stone';
          quantity = 2;
          summary = '击退守境妖兽，获得两枚灵石。';
        } else {
          summary = '守境妖兽逼退了你。此次未能深入，调整状态后可以再次挑战。';
        }
        break;
      case 3:
        encounter = DungeonEncounterType.insight;
        success = true;
        reward = 'cultivation_supply';
        quantity = 1;
        summary = '你在残碑中读到古修心得，获得一份修炼补给。';
        break;
      case 4:
        encounter = DungeonEncounterType.treasure;
        success = roll < chance;
        if (success) {
          reward = 'spirit_stone';
          quantity = 4;
          summary = '破开守护禁制，取得四枚灵石。';
        } else {
          summary = '禁制反震，你未能打开宝匣。';
        }
        break;
      case 5:
        encounter = DungeonEncounterType.boss;
        success = roll < chance;
        if (success) {
          reward = 'legacy_relic';
          quantity = 1;
          bossDefeated = true;
          summary = '击败秘境守护者，核心区域向你开放。';
        } else {
          summary = '守护者尚未被击败，秘境核心仍然封闭。';
        }
        break;
      default:
        throw StateError('未知秘境阶段');
    }

    final nextDungeon = dungeon.copyWith(
      exploredStages: success ? stage : dungeon.exploredStages,
      bossDefeated: bossDefeated || dungeon.bossDefeated,
      obtainedResources: success && reward != null
          ? [...dungeon.obtainedResources, reward]
          : dungeon.obtainedResources,
      eventHistory: [...dungeon.eventHistory, '第$stage层：$summary'],
    );
    return DungeonExploration(
      dungeon: nextDungeon,
      stage: stage,
      encounter: encounter,
      success: success,
      summary: summary,
      rewardItemId: success ? reward : null,
      rewardQuantity: success ? quantity : 0,
    );
  }
}
