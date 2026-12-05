import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/character.dart';
import 'package:wandao_changsheng/domain/core_game_repository.dart';
import 'package:wandao_changsheng/domain/cultivation_repository.dart';
import 'package:wandao_changsheng/domain/cultivation_service.dart';
import 'package:wandao_changsheng/domain/cultivation_system.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/game_inventory_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late CoreGameRepository characters;
  late CultivationRepository cultivation;
  late GameInventoryRepository inventory;
  late CultivationService service;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    characters = CoreGameRepository(database: database);
    cultivation = CultivationRepository(database: database);
    inventory = GameInventoryRepository(database: database);
    service = CultivationService(
      characters: characters,
      cultivation: cultivation,
      inventory: inventory,
    );
  });

  tearDown(() async => database.closeForTests());

  test('automatic cultivation runs once per world day and persists experience', () async {
    const player = PlayerCharacter(id: 'idle-player', name: '王云成');
    const state = CultivationState(
      energy: 100,
      autoCultivation: true,
      technique: CultivationTechnique(
        id: 'breath', name: '吐纳诀', tier: 1, proficiency: 100,
      ),
      techniques: [
        CultivationTechnique(
          id: 'breath', name: '吐纳诀', tier: 1, proficiency: 100,
        ),
      ],
    );
    await characters.saveCharacter(player);
    await cultivation.save(player.id, state);

    final updated = await service.processWorldDay(player: player, day: 1);
    expect(updated, isNotNull);
    expect(updated!.experience, greaterThan(0));

    final replay = await service.processWorldDay(player: updated, day: 1);
    expect(replay, isNull);
    final saved = await characters.loadCharacter(player.id);
    expect(saved!.experience, updated.experience);
  });

  test('automatic cultivation does nothing when idle mode is disabled', () async {
    const player = PlayerCharacter(id: 'manual-player', name: '沈行商');
    await characters.saveCharacter(player);
    await cultivation.save(player.id, const CultivationState(autoCultivation: false));
    final result = await service.processWorldDay(player: player, day: 1);
    expect(result, isNull);
    expect((await characters.loadCharacter(player.id))!.experience, 0);
  });
}
