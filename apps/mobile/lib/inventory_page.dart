import 'package:flutter/material.dart';

import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/game_item.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final _repository = GameInventoryRepository();
  late Future<List<InventoryEntry>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = _repository.load();
  }

  Future<void> _refresh() async {
    setState(() => _entries = _repository.load());
    await _entries;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('万界行囊 · 统一物品库')),
    body: FutureBuilder<List<InventoryEntry>>(
      future: _entries,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('物品数据读取失败：${snapshot.error}'));
        }
        final entries = snapshot.data ?? const <InventoryEntry>[];
        if (entries.isEmpty) {
          return const Center(child: Text('行囊暂时空空如也。探索与成长将逐步填满这里。'));
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Card(
                child: ListTile(
                  leading: Icon(_icon(entry.item.category),
                    color: const Color(0xFFD7BD88)),
                  title: Text(entry.item.name),
                  subtitle: Text('${_category(entry.item.category)} · ${entry.item.description}'),
                  trailing: Text('× ${entry.quantity}',
                    style: const TextStyle(fontSize: 17,
                      color: Color(0xFFD7BD88), fontWeight: FontWeight.bold)),
                ),
              );
            },
          ),
        );
      },
    ),
  );

  String _category(GameItemCategory category) => switch (category) {
    GameItemCategory.consumable => '消耗品',
    GameItemCategory.material => '材料',
    GameItemCategory.seed => '种子',
    GameItemCategory.cosmetic => '外观',
    GameItemCategory.token => '凭证',
    GameItemCategory.relic => '遗物',
  };

  IconData _icon(GameItemCategory category) => switch (category) {
    GameItemCategory.consumable => Icons.inventory_2_outlined,
    GameItemCategory.material => Icons.diamond_outlined,
    GameItemCategory.seed => Icons.grass,
    GameItemCategory.cosmetic => Icons.auto_awesome,
    GameItemCategory.token => Icons.confirmation_number_outlined,
    GameItemCategory.relic => Icons.military_tech_outlined,
  };
}
