import 'package:flutter/material.dart';

import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'cultivation_page.dart';
import 'technique_workshop_page.dart';
import 'relationship_page.dart';
import 'domain/game_item.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final _repository = GameInventoryRepository();
  late Future<List<InventoryEntry>> _entries;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _entries = _repository.load();
  }

  Future<void> _refresh() async {
    setState(() => _entries = _repository.load());
    await _entries;
  }


  Future<void> _openBundle(InventoryEntry entry) async {
    final contents = GameItemCatalog.bundleContents[entry.item.id];
    if (contents == null || _busy || entry.quantity < 1) return;
    final preview = contents.entries.map((reward) {
      final item = GameItemCatalog.get(reward.key);
      return '${item?.name ?? reward.key} × ${reward.value}';
    }).join('\n');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('开启${entry.item.name}？'),
        content: Text('将消耗 1 个礼包，获得：\n$preview'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('暂不开启')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认开启')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final rewards = await _repository.openBundle(
        itemId: entry.item.id,
        sourceId: 'bundle-${entry.item.id}-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      final summary = rewards.entries.map((reward) {
        final item = GameItemCatalog.get(reward.key);
        return '${item?.name ?? reward.key} × ${reward.value}';
      }).join('、');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(rewards.isEmpty ? '该礼包已处理，请刷新行囊。' : '开启成功：$summary'),
      ));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('礼包开启失败：$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useItem(InventoryEntry entry) async {
    switch (entry.item.id) {
      case 'spirit_stone':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CultivationPage()),
        );
        break;
      case 'research_material':
      case 'legacy_relic':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TechniqueWorkshopPage()),
        );
        break;
      case 'keepsake_token':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const RelationshipPage()),
        );
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('该物品需要在对应的世界系统中使用。')),
        );
    }
    if (mounted) await _refresh();
  }

  String _usageHint(String itemId) => switch (itemId) {
    'spirit_stone' => '修炼聚灵阵与境界突破材料',
    'research_material' => '自创功法与推演材料',
    'legacy_relic' => '完善功法、修复缺陷的传承材料',
    'keepsake_token' => '人物赠礼，影响好感与信任',
    'seed_bundle' => '农业种植材料',
    'legacy_relic' => '秘境传承遗物',
    _ => '可在对应系统中使用',
  };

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
                  subtitle: Text('${_category(entry.item.category)} · ${entry.item.description}\n用途：${_usageHint(entry.item.id)}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('× ${entry.quantity}',
                        style: const TextStyle(fontSize: 17,
                          color: Color(0xFFD7BD88), fontWeight: FontWeight.bold)),
                      if (GameItemCatalog.bundleContents.containsKey(entry.item.id))
                        IconButton(
                          tooltip: '开启礼包',
                          onPressed: _busy ? null : () => _openBundle(entry),
                          icon: const Icon(Icons.card_giftcard_outlined),
                        )
                      else if (entry.item.id == 'spirit_stone' || entry.item.id == 'research_material' || entry.item.id == 'legacy_relic' || entry.item.id == 'keepsake_token')
                        TextButton(
                          onPressed: _busy ? null : () => _useItem(entry),
                          child: Text(entry.item.id == 'spirit_stone' ? '修行使用' : entry.item.id == 'keepsake_token' ? '赠礼使用' : '功法使用'),
                        ),
                    ],
                  ),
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
