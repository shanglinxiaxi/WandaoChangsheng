import 'package:sqflite/sqflite.dart';

import 'game_database.dart';
import 'game_inventory.dart';
import 'game_item.dart';

class GameInventoryRepository {
  GameInventoryRepository({GameDatabase? database})
      : _database = database ?? GameDatabase.instance;
  final GameDatabase _database;

  Future<void> seedCatalog() async {
    final db = await _database.database;
    final batch = db.batch();
    for (final item in GameItemCatalog.items) {
      batch.insert('items', {
        'id': item.id, 'name': item.name, 'category': item.category.name,
        'stack_limit': item.stackLimit, 'description': item.description,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  Future<List<InventoryEntry>> load() async {
    final db = await _database.database;
    await seedCatalog();
    final rows = await db.rawQuery('''
      SELECT i.id, i.name, i.category, i.stack_limit, i.description,
             COALESCE(v.quantity, 0) AS quantity
      FROM items i LEFT JOIN inventory v ON v.item_id = i.id
      WHERE COALESCE(v.quantity, 0) > 0 ORDER BY i.category, i.name
    ''');
    return rows.map((row) {
      final category = GameItemCategory.values.firstWhere(
        (value) => value.name == row['category'],
        orElse: () => GameItemCategory.material,
      );
      return InventoryEntry(
        item: GameItem(id: row['id'] as String, name: row['name'] as String,
          category: category, stackLimit: row['stack_limit'] as int,
          description: row['description'] as String),
        quantity: row['quantity'] as int,
      );
    }).toList(growable: false);
  }

  Future<int> quantity(String itemId) async {
    final db = await _database.database;
    final rows = await db.query('inventory', columns: ['quantity'],
      where: 'item_id = ?', whereArgs: [itemId]);
    return rows.isEmpty ? 0 : rows.first['quantity'] as int;
  }

  Future<void> apply(InventoryChange change) async {
    final db = await _database.database;
    await seedCatalog();
    await db.transaction((txn) async {
      final itemRows = await txn.query('items', where: 'id = ?',
        whereArgs: [change.itemId]);
      if (itemRows.isEmpty) throw StateError('Unknown item: ${change.itemId}');
      final duplicate = await txn.query('inventory_ledger',
        where: 'item_id = ? AND source_type = ? AND source_id = ?',
        whereArgs: [change.itemId, change.sourceType, change.sourceId]);
      if (duplicate.isNotEmpty) return;
      final currentRows = await txn.query('inventory', columns: ['quantity'],
        where: 'item_id = ?', whereArgs: [change.itemId]);
      final current = currentRows.isEmpty ? 0 : currentRows.first['quantity'] as int;
      final next = current + change.delta;
      final stackLimit = itemRows.first['stack_limit'] as int;
      if (next < 0 || next > 999999999 || next > stackLimit * 100000) {
        throw StateError('Inventory quantity out of allowed range');
      }
      await txn.insert('inventory', {'item_id': change.itemId, 'quantity': next},
        conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('inventory_ledger', {
        'item_id': change.itemId, 'delta': change.delta,
        'source_type': change.sourceType, 'source_id': change.sourceId,
        'note': change.note, 'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    });
  }
  Future<Map<String, int>> openBundle({
    required String itemId,
    required String sourceId,
  }) async {
    final contents = GameItemCatalog.bundleContents[itemId];
    if (contents == null || contents.isEmpty) {
      throw StateError('该物品不是可开启的礼包');
    }
    if (sourceId.trim().isEmpty) throw ArgumentError('礼包开启编号不能为空');
    await seedCatalog();
    final db = await _database.database;
    return db.transaction((txn) async {
      final prior = await txn.query(
        'inventory_ledger',
        where: 'item_id = ? AND source_type = ? AND source_id = ?',
        whereArgs: [itemId, 'bundle_open', sourceId],
        limit: 1,
      );
      if (prior.isNotEmpty) return const <String, int>{};

      final bundleRows = await txn.query(
        'inventory',
        columns: ['quantity'],
        where: 'item_id = ?',
        whereArgs: [itemId],
        limit: 1,
      );
      final bundleCount = bundleRows.isEmpty ? 0 : bundleRows.single['quantity'] as int;
      if (bundleCount < 1) throw StateError('礼包数量不足');

      for (final reward in contents.entries) {
        final itemRows = await txn.query(
          'items',
          where: 'id = ?',
          whereArgs: [reward.key],
          limit: 1,
        );
        if (itemRows.isEmpty) throw StateError('礼包奖励物品不存在：${reward.key}');
        final currentRows = await txn.query(
          'inventory',
          columns: ['quantity'],
          where: 'item_id = ?',
          whereArgs: [reward.key],
          limit: 1,
        );
        final current = currentRows.isEmpty ? 0 : currentRows.single['quantity'] as int;
        final next = current + reward.value;
        final stackLimit = itemRows.single['stack_limit'] as int;
        if (next < 0 || next > 999999999 || next > stackLimit * 100000) {
          throw StateError('礼包奖励超出物品堆叠上限：${reward.key}');
        }
        await txn.insert(
          'inventory',
          {'item_id': reward.key, 'quantity': next},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.insert('inventory_ledger', {
          'item_id': reward.key,
          'delta': reward.value,
          'source_type': 'bundle_reward',
          'source_id': '$sourceId:${reward.key}',
          'note': '开启${GameItemCatalog.get(itemId)?.name ?? itemId}获得',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }

      await txn.insert(
        'inventory',
        {'item_id': itemId, 'quantity': bundleCount - 1},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert('inventory_ledger', {
        'item_id': itemId,
        'delta': -1,
        'source_type': 'bundle_open',
        'source_id': sourceId,
        'note': '开启礼包',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      return Map.unmodifiable(contents);
    });
  }

}
