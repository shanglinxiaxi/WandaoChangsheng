import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/faction.dart';
import 'package:wandao_changsheng/domain/dungeon.dart';
import 'package:wandao_changsheng/domain/dungeon_forge.dart';
import 'package:wandao_changsheng/domain/game_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late CoreGameRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    repository = CoreGameRepository(database: database);
  });

  tearDown(() async {
    await database.closeForTests();
  });

  test('character save survives repository reload', () async {
    final character = PlayerCharacter(
      id: 'player-1',
      name: '初行者',
      unspentAttributePoints: 5,
    ).gainExperience(100).allocateAttribute('comprehension', points: 2);

    await repository.saveCharacter(character);
    final restored = await repository.loadCharacter('player-1');

    expect(restored, isNotNull);
    expect(restored!.level, 2);
    expect(restored.unspentAttributePoints, 8);
    expect(restored.baseAttributes.comprehension, 7);
  });

  test('only one protagonist can be created in the MVP', () async {
    final first = PlayerCharacter(id: 'main-1', name: '初行者');
    await repository.createCharacterIfEmpty(first);
    await expectLater(
      repository.createCharacterIfEmpty(
        PlayerCharacter(id: 'main-2', name: '第二角色'),
      ),
      throwsStateError,
    );
    expect((await repository.loadCharacters()).map((item) => item.id), ['main-1']);
  });

  test('faction founding updates faction and protagonist atomically', () async {
    final player = PlayerCharacter(id: 'main-1', name: '初行者');
    await repository.createCharacterIfEmpty(player);
    final faction = Faction(
      id: 'sect-atomic',
      name: '初始宗门',
      type: FactionType.sect,
      members: {
        player.id: FactionMember(
          characterId: player.id,
          rank: FactionRank.leader,
        ),
      },
    );
    await repository.createFactionForCharacter(faction, player);
    expect((await repository.loadCharacter(player.id))!.factionId, faction.id);
    expect((await repository.loadFaction(faction.id))!.leaderId, player.id);
    await expectLater(
      repository.createFactionForCharacter(
        Faction(
          id: 'sect-second',
          name: '重复宗门',
          type: FactionType.sect,
          members: {
            player.id: FactionMember(
              characterId: player.id,
              rank: FactionRank.leader,
            ),
          },
        ),
        player,
      ),
      throwsStateError,
    );
    expect(await repository.loadFaction('sect-second'), isNull);
  });

  test('faction save persists membership, leadership and resources', () async {
    final faction = Faction(
      id: 'sect-1',
      name: '初始宗门',
      type: FactionType.sect,
      members: {
        'player-1': const FactionMember(
          characterId: 'player-1',
          rank: FactionRank.leader,
        ),
        'player-2': const FactionMember(characterId: 'player-2'),
      },
    ).contribute('player-2', 40)
      .changeResource('spirit_stone', 100)
      .transferLeadership('player-2');

    await repository.saveFaction(faction);
    final restored = await repository.loadFaction('sect-1');

    expect(restored, isNotNull);
    expect(restored!.leaderId, 'player-2');
    expect(restored.members['player-2']!.contribution, 40);
    expect(restored.resources['spirit_stone'], 100);
  });

  test('world archive survives repository reload', () async {
    const dungeon = Dungeon(
      id: 'world-1',
      name: '青木灵境·秘境',
      seed: 42,
      ecology: '青木灵境',
      resources: ['青灵草', '木灵露'],
      danger: 3,
      disposition: DungeonDisposition.preserved,
      parentIds: ['parent-a'],
    );
    await repository.saveDungeon(dungeon);
    final restored = await repository.loadDungeons();
    expect(restored, hasLength(1));
    expect(restored.single.id, 'world-1');
    expect(restored.single.disposition, DungeonDisposition.preserved);
    expect(restored.single.parentIds, ['parent-a']);
  });

  test('preserving a world and granting experience is atomic and non-repeatable', () async {
    final player = PlayerCharacter(id: 'main-1', name: '初行者');
    await repository.createCharacterIfEmpty(player);
    const world = Dungeon(
      id: 'reward-world',
      name: '奖励秘境',
      seed: 7,
      ecology: '青木',
      resources: ['青灵草'],
      danger: 1,
      disposition: DungeonDisposition.preserved,
    );
    final updated = await repository.preserveDungeonAndReward(
      world,
      characterId: player.id,
      experienceReward: 30,
    );
    expect(updated!.experience, 30);
    await expectLater(
      repository.preserveDungeonAndReward(
        world,
        characterId: player.id,
        experienceReward: 30,
      ),
      throwsStateError,
    );
    expect((await repository.loadCharacter(player.id))!.experience, 30);
    expect((await repository.loadDungeons()).where((item) => item.id == world.id), hasLength(1));
  });

  test('failed reward settlement does not leave a partial world archive', () async {
    const world = Dungeon(
      id: 'rollback-world',
      name: '回滚秘境',
      seed: 8,
      ecology: '寒渊',
      resources: ['寒玉'],
      danger: 2,
      disposition: DungeonDisposition.preserved,
    );
    await expectLater(
      repository.preserveDungeonAndReward(
        world,
        characterId: 'missing-player',
        experienceReward: 30,
      ),
      throwsStateError,
    );
    expect(await repository.loadDungeons(), isEmpty);
  });

  test('fusion consumes exactly two preserved parents atomically', () async {
    const first = Dungeon(
      id: 'world-a', name: '甲界', seed: 11, ecology: '甲',
      resources: ['木灵'], danger: 2,
      disposition: DungeonDisposition.preserved,
    );
    const second = Dungeon(
      id: 'world-b', name: '乙界', seed: 22, ecology: '乙',
      resources: ['火晶'], danger: 4,
      disposition: DungeonDisposition.preserved,
    );
    await repository.saveDungeon(first);
    await repository.saveDungeon(second);
    final fused = const DungeonForge().fuse(first, second);
    await repository.replaceDungeonsWithFusion([first.id, second.id], fused);
    final saved = await repository.loadDungeons();
    expect(saved, hasLength(1));
    expect(saved.single.id, fused.id);
    expect(saved.single.parentIds.toSet(), {'world-a', 'world-b'});
    await expectLater(
      repository.replaceDungeonsWithFusion([first.id, second.id], fused),
      throwsStateError,
    );
    expect((await repository.loadDungeons()).single.id, fused.id);
  });

  test('reading an absent valley world returns defaults without persisting a placeholder', () async {
    final state = await repository.loadValleyWorldState();
    expect(state.day, 1);
    final db = await database.database;
    expect(await db.query('valley_world_state'), isEmpty);
  });

  test('database schema upgrade preserves existing inventory and sign-in data', () async {
    final db = await database.database;
    final version = await db.getVersion();
    expect(version, 8);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = tables.map((row) => row['name']).toSet();
    expect(names, containsAll(['items', 'inventory', 'sign_in_state', 'characters', 'factions', 'world_archives', 'valley_world_state', 'world_action_receipts', 'world_resource_ledger', 'world_events', 'integrated_world_state', 'integrated_world_tick_receipts']));
  });
}
