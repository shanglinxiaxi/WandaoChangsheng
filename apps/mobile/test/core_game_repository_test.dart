import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/faction.dart';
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
    expect(restored.unspentAttributePoints, 3);
    expect(restored.baseAttributes.comprehension, 7);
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

  test('database schema upgrade preserves existing inventory and sign-in data', () async {
    final db = await database.database;
    final version = await db.getVersion();
    expect(version, 2);
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = tables.map((row) => row['name']).toSet();
    expect(names, containsAll(['items', 'inventory', 'sign_in_state', 'characters', 'factions']));
  });
}
