import 'package:flutter/material.dart';

import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/dungeon.dart';
import 'domain/dungeon_adventure.dart';
import 'domain/dungeon_forge.dart';
import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/game_item.dart';
import 'domain/world_calendar.dart';
import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';

class DungeonAdventurePage extends StatefulWidget {
  const DungeonAdventurePage({
    super.key,
    required this.dungeon,
    required this.player,
  });
  final Dungeon dungeon;
  final PlayerCharacter player;

  @override
  State<DungeonAdventurePage> createState() => _DungeonAdventurePageState();
}

class _DungeonAdventurePageState extends State<DungeonAdventurePage> {
  final _repository = CoreGameRepository();
  final _inventory = GameInventoryRepository();
  final _engine = const DungeonAdventureEngine();
  late Dungeon _dungeon;
  late PlayerCharacter _player;
  int _worldDay = 1;
  ProgressionNames _names = const ProgressionNames();
  bool _busy = false;
  String _message = '秘境分为五层：探查、守境、悟道、宝藏与核心守护者。';

  @override
  void initState() {
    super.initState();
    _dungeon = widget.dungeon;
    _player = widget.player;
    _enter();
  }

  Future<void> _enter() async {
    try {
      final world = await _repository.loadIntegratedWorldState();
      _worldDay = world.society.day;
      _names = await ProgressionNamesRepository().load();
      if (!_dungeon.entered) {
        _dungeon = _engine.enter(_dungeon);
        await _repository.saveDungeon(_dungeon);
      }
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _message = '进入秘境失败：$error');
    }
  }

  Future<void> _explore() async {
    if (_busy || !_dungeon.entered || _dungeon.bossDefeated) return;
    setState(() => _busy = true);
    try {
      final attempt = _dungeon.eventHistory.length;
      final codeSum = _player.id.codeUnits.fold<int>(0, (sum, value) => sum + value);
      final roll = (_dungeon.seed + (_dungeon.exploredStages + 1) * 43 +
          _worldDay * 17 + attempt * 29 + codeSum) % 100;
      final result = _engine.exploreNext(
        dungeon: _dungeon,
        player: _player,
        roll: roll,
      );
      if (result.rewardItemId != null && result.rewardQuantity > 0) {
        await _inventory.apply(InventoryChange(
          itemId: result.rewardItemId!,
          delta: result.rewardQuantity,
          sourceType: 'dungeon_reward',
          sourceId: '${_dungeon.id}:event:$attempt',
          note: '${_dungeon.name}第${result.stage}层探索所得',
        ));
      }
      await _repository.saveDungeon(result.dungeon);
      if (!mounted) return;
      setState(() {
        _dungeon = result.dungeon;
        _message = result.summary;
      });
    } catch (error) {
      if (mounted) setState(() => _message = '探索未能结算：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete() async {
    if (_busy || !_dungeon.bossDefeated || _dungeon.rewardClaimed) return;
    setState(() => _busy = true);
    try {
      final preserved = const DungeonForge().preserve(_dungeon);
      final updated = await _repository.preserveDungeonAndReward(
        preserved,
        characterId: _player.id,
        experienceReward: 30,
      );
      if (!mounted) return;
      setState(() {
        _dungeon = preserved.copyWith(rewardClaimed: true);
        if (updated != null) _player = updated;
        _message = '秘境核心已攻克，档案已保存，人物获得 30 点修为。';
      });
      Navigator.of(context).pop(_dungeon);
    } catch (error) {
      if (mounted) setState(() => _message = '秘境结算失败：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _stageName(int stage) => switch (stage) {
    1 => '灵境初探',
    2 => '守境妖兽',
    3 => '古修遗刻',
    4 => '禁制宝藏',
    5 => '核心守护者',
    _ => '未知区域',
  };

  @override
  Widget build(BuildContext context) {
    final progress = _dungeon.exploredStages / 5;
    final remaining = (5 - _dungeon.exploredStages).clamp(0, 5);
    return Scaffold(
      appBar: AppBar(
        title: const Text('秘境探索'),
        actions: [
          IconButton(
            tooltip: '离开秘境',
            onPressed: _busy ? null : () => Navigator.of(context).pop(_dungeon),
            icon: const Icon(Icons.exit_to_app),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _hero(),
          const SizedBox(height: 14),
          const Text('探索进度', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            LinearProgressIndicator(value: progress, minHeight: 8),
            const SizedBox(height: 8),
            Text('已探索 ${_dungeon.exploredStages} / 5 层 · 尚余 $remaining 层'),
            const SizedBox(height: 12),
            for (var stage = 1; stage <= 5; stage++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  stage <= _dungeon.exploredStages
                      ? Icons.check_circle
                      : stage == _dungeon.exploredStages + 1
                          ? Icons.radio_button_checked
                          : Icons.lock_outline,
                  color: stage <= _dungeon.exploredStages
                      ? const Color(0xFFD7BD88) : Colors.white38,
                ),
                title: Text(_stageName(stage)),
                subtitle: Text(stage <= _dungeon.exploredStages
                    ? '已完成'
                    : stage == _dungeon.exploredStages + 1
                        ? '当前可探索'
                        : '尚未开启'),
              ),
          ])),
          const SizedBox(height: 14),
          _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('秘境资源', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(_dungeon.resources.join('、')),
            const SizedBox(height: 10),
            const Text('已获得物资', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(_dungeon.obtainedResources.isEmpty
                ? '尚未获得'
                : _dungeon.obtainedResources.map((id) => GameItemCatalog.get(id)?.name ?? id).join('、')),
          ])),
          const SizedBox(height: 14),
          if (!_dungeon.bossDefeated)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _explore,
                icon: const Icon(Icons.explore),
                label: Text(_busy ? '正在探索…' : '探索下一层'),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _complete,
                icon: const Icon(Icons.workspace_premium),
                label: const Text('攻克核心 · 结算并保存秘境'),
              ),
            ),
          const SizedBox(height: 12),
          _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('探索记录', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (_dungeon.eventHistory.isEmpty)
              const Text('尚无探索记录。')
            else
              ..._dungeon.eventHistory.reversed.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(entry, style: const TextStyle(height: 1.4)),
              )),
          ])),
          const SizedBox(height: 12),
          _panel(Text(_message, style: const TextStyle(height: 1.5))),
          const SizedBox(height: 8),
          const Text(
            '秘境的意义：探索未知区域、获取稀有资源、发现古修知识、遭遇守护者，并将探索成果写入世界档案。失败不会推进层数，也不会凭空发放奖励。',
            style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _hero() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(
        colors: [Color(0xFF3E4A3B), Color(0xFF22252A), Color(0xFF171A20)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF8D9A6B)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('未知天地 · 探索之门', style: TextStyle(color: Color(0xFFD6D8A2), letterSpacing: 2)),
      const SizedBox(height: 8),
      Text(_dungeon.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      Text('${_dungeon.ecology} · 危险度 ${_dungeon.danger}/10'),
      const SizedBox(height: 10),
      Text('探索者：${_player.name} · ${_player.realm}'),
      Text(WorldCalendar(eraName: _names.eraName).format(_worldDay), style: const TextStyle(color: Colors.white70)),
    ]),
  );

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF20232B),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF393B42)),
    ),
    child: child,
  );
}
