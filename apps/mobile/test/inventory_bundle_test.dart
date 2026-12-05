import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wandao_changsheng/domain/game_database.dart';
import 'package:wandao_changsheng/domain/game_inventory.dart';
import 'package:wandao_changsheng/domain/game_inventory_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GameDatabase database;
  late GameInventoryRepository inventory;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    database = GameDatabase(testPath: inMemoryDatabasePath);
    inventory = GameInventoryRepository(database: database);
  });

  tearDown(() async => database.closeForTests());

  test('opening a starter bundle consumes one pack and grants every reward atomically', () async {
    await inventory.apply(const InventoryChange(
      itemId: 'starter_supply', delta: 1,
      sourceType: 'test_grant', sourceId: 'starter-1',
    ));
    final rewards = await inventory.openBundle(
      itemId: 'starter_supply', sourceId: 'open-starter-1',
    );
    expect(rewards, containsPair('cultivation_supply', 2));
    expect(rewards, containsPair('spirit_stone', 5));
    expect(await inventory.quantity('starter_supply'), 0);
    expect(await inventory.quantity('cultivation_supply'), 2);
    expect(await inventory.quantity('spirit_stone'), 5);
  });

  test('bundle opening is idempotent for the same source id', () async {
    await inventory.apply(const InventoryChange(
      itemId: 'starter_supply', delta: 1,
      sourceType: 'test_grant', sourceId: 'starter-2',
    ));
    await inventory.openBundle(itemId: 'starter_supply', sourceId: 'open-starter-2');
    final replay = await inventory.openBundle(
      itemId: 'starter_supply', sourceId: 'open-starter-2',
    );
    expect(replay, isEmpty);
    expect(await inventory.quantity('spirit_stone'), 5);
    expect(await inventory.quantity('starter_supply'), 0);
  });

  test('unknown bundle cannot consume inventory', () async {
    await inventory.apply(const InventoryChange(
      itemId: 'research_material', delta: 1,
      sourceType: 'test_grant', sourceId: 'material-1',
    ));
    await expectLater(
      inventory.openBundle(itemId: 'research_material', sourceId: 'open-material-1'),
      throwsStateError,
    );
    expect(await inventory.quantity('research_material'), 1);
  });
}
