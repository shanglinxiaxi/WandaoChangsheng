import 'package:flutter/material.dart';

import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/cultivation_repository.dart';
import 'domain/cultivation_system.dart';
import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';
import 'domain/world_calendar.dart';
import 'technique_workshop_page.dart';

class CultivationPage extends StatefulWidget {
  const CultivationPage({super.key});

  @override
  State<CultivationPage> createState() => _CultivationPageState();
}

class _CultivationPageState extends State<CultivationPage> {
  final _characters = CoreGameRepository();
  final _cultivation = CultivationRepository();
  final _inventory = GameInventoryRepository();
  final _namesRepository = ProgressionNamesRepository();
  ProgressionNames _names = const ProgressionNames();
  PlayerCharacter? _player;
  CultivationState? _state;
  int _worldDay = 1;
  int _hours = 4;
  bool _formation = false;
  bool _loading = true;
  bool _busy = false;
  String _message = '静心凝神，按自身根骨与功法运转周天。';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final characters = await _characters.loadCharacters();
      final world = await _characters.loadIntegratedWorldState();
      final names = await _namesRepository.load();
      if (!mounted) return;
      if (characters.isEmpty) {
        setState(() => _loading = false);
        return;
      }
      final player = characters.first;
      final saved = await _cultivation.load(player.id);
      final bagStones = await _inventory.quantity('spirit_stone');
      var state = saved ?? CultivationState(
        experience: player.experience,
        energy: 100,
        spiritStones: bagStones,
        technique: const CultivationTechnique(
          id: 'starter-breathing-art',
          name: '基础吐纳诀',
          tier: 1,
          proficiency: 100,
          bonusPercent: 0,
        ),
        techniques: const [CultivationTechnique(
          id: 'starter-breathing-art', name: '基础吐纳诀', tier: 1,
          proficiency: 100, bonusPercent: 0,
        )],
      );
      if (state.realm == CultivationRealm.mortal && player.realm != '凡人') {
        state = state.copyWith(realm: cultivationRealmFromName(player.realm));
      }
      if (state.techniques.isEmpty && state.technique != null) {
        state = state.copyWith(techniques: [state.technique!]);
      }
      state = state.copyWith(spiritStones: bagStones);
      if (state.lastPracticeDay < world.society.day) {
        final elapsedDays = (world.society.day - state.lastPracticeDay).clamp(1, 365).toInt();
        state = state.copyWith(
          energy: (state.energy + elapsedDays * 25).clamp(0, 100).toInt(),
          dailyExperience: 0,
          lastPracticeDay: world.society.day,
        );
        await _cultivation.save(player.id, state);
      }
      setState(() {
        _player = player;
        _state = state.copyWith(experience: player.experience);
        _worldDay = world.society.day;
        _names = names;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _message = '修行资料读取失败：$error';
      });
    }
  }

  Future<void> _toggleAutoCultivation(bool value) async {
    final player = _player;
    final state = _state;
    if (player == null || state == null || _busy) return;
    final updated = state.copyWith(autoCultivation: value);
    await _cultivation.save(player.id, updated);
    if (mounted) setState(() {
      _state = updated;
      _message = value
          ? '已开启闭关放置：每推进一个世界日，自动进行一次四时辰修炼。'
          : '已关闭自动修炼。';
    });
  }

  Future<void> _breakthrough() async {
    final player = _player;
    final state = _state;
    if (player == null || state == null || _busy) return;
    setState(() => _busy = true);
    try {
      final roll = (_worldDay * 37 + state.realmProgress * 13 +
          state.realmStage * 19 + player.effectiveAttributes.comprehension * 7) % 100;
      final result = const CultivationEngine().attemptBreakthrough(
        current: state,
        day: _worldDay,
        comprehension: player.effectiveAttributes.comprehension,
        constitution: player.effectiveAttributes.constitution,
        roll: roll,
      );
      final costId = 'breakthrough:${player.id}:$_worldDay:${state.realm.name}:${state.realmStage}:${state.realmProgress}';
      await _inventory.apply(InventoryChange(
        itemId: 'spirit_stone',
        delta: -3,
        sourceType: 'realm_breakthrough',
        sourceId: costId,
        note: '境界突破消耗',
      ));
      final updatedPlayer = player.copyWith(realm: _names.realm(result.state.realm.index));
      await _characters.saveCharacter(updatedPlayer);
      await _cultivation.save(player.id, result.state);
      if (!mounted) return;
      setState(() {
        _player = updatedPlayer;
        _state = result.state;
        _message = '${result.message} 成功率：${result.successChance}%。';
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '突破未能结算：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  Future<void> _openWorkshop() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const TechniqueWorkshopPage()),
    );
    await _load();
  }

  Future<void> _practice() async {
    final player = _player;
    final state = _state;
    if (player == null || state == null || _busy) return;
    setState(() => _busy = true);
    try {
      final codeSum = player.id.codeUnits.fold<int>(0, (sum, value) => sum + value);
      final result = const CultivationEngine().practice(
        state,
        CultivationInput(
          day: _worldDay,
          hours: _hours,
          constitution: player.effectiveAttributes.constitution,
          comprehension: player.effectiveAttributes.comprehension,
          environmentQuality: _formation ? 70 : 20,
          insightRoll: (_worldDay * 97 + codeSum + state.insightCount * 31 +
              state.dailyExperience * 17 + (state.technique?.proficiency ?? 0) * 13) % 10000,
          experienceCount: player.level,
          technique: state.technique,
          realmDailyCap: 100,
          spiritStoneCostPerSession: _formation ? 1 : 0,
        ),
      );
      if (result.spiritStonesSpent > 0) {
        await _inventory.apply(InventoryChange(
          itemId: 'spirit_stone',
          delta: -result.spiritStonesSpent,
          sourceType: 'cultivation_array',
          sourceId: '${player.id}:$_worldDay:${state.dailyExperience}:$_hours:${state.insightCount}',
          note: '聚灵阵辅助修炼',
        ));
      }
      final updatedPlayer = result.gainedExperience > 0
          ? player.gainExperience(result.gainedExperience)
          : player;
      await _characters.saveCharacter(updatedPlayer);
      await _cultivation.save(player.id, result.state);
      if (!mounted) return;
      setState(() {
        _player = updatedPlayer;
        _state = result.state;
        _message = result.message;
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '本次修炼未结算：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    final state = _state;
    final date = WorldCalendar(eraName: _names.eraName).dateAt(_worldDay);
    final progress = player == null
        ? 0.0
        : (player.experience / player.experienceToNextLevel).clamp(0.0, 1.0);
    final dailyUsed = state != null && state.lastPracticeDay == _worldDay
        ? state.dailyExperience : 0;
    return Scaffold(
      appBar: AppBar(title: const Text('修行洞府 · 吐纳周天')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : player == null || state == null
              ? const Center(child: Text('请先创建修行者，再进入洞府。'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _heroCard(player, state, date.display, date.season),
                    const SizedBox(height: 12),
                    _sectionTitle('修为进境'),
                    _panel(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text(_names.realm(state.realm.index), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          Text('${_names.realmStage(state.realmStage)} · 等级 ${player.level}', style: const TextStyle(color: Color(0xFFD7BD88))),
                        ]),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(value: progress, minHeight: 8),
                        const SizedBox(height: 8),
                        Text('修为 ${player.experience} / ${player.experienceToNextLevel}'),
                        const SizedBox(height: 8),
                        Text('境界积累 ${state.realmProgress} / ${const CultivationEngine().requiredBreakthroughProgress(state)}'),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (state.realmProgress / const CultivationEngine().requiredBreakthroughProgress(state)).clamp(0.0, 1.0),
                          minHeight: 5,
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _busy || state.realmProgress < const CultivationEngine().requiredBreakthroughProgress(state) ? null : _breakthrough,
                            icon: const Icon(Icons.bolt),
                            label: const Text('尝试突破境界 · 消耗 3 灵石'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(children: [
                          _stat('今日修为', '$dailyUsed / 100'),
                          _stat('剩余精力', '${state.energy}'),
                          _stat('灵石', '${state.spiritStones}'),
                        ]),
                      ],
                    )),
                    const SizedBox(height: 12),
                    _sectionTitle('当前功法'),
                    _panel(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(state.technique?.name ?? '尚未掌握功法',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFE1C991))),
                        const SizedBox(height: 6),
                        Text('层次：第${state.technique?.tier ?? 0}层 · 熟练度：${state.technique?.proficiency ?? 0} / 10000'),
                        Text('修炼效率加成：${state.technique?.effectiveBonusPercent ?? 0}%'),
                        if (state.technique?.defects.isNotEmpty ?? false)
                          Text('功法缺陷：${state.technique!.defects.join('、')}', style: const TextStyle(color: Colors.orangeAccent)),
                        const SizedBox(height: 8),
                        Text('顿悟次数：${state.insightCount} · 悟性：${player.effectiveAttributes.comprehension}'),
                      ],
                    )),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _openWorkshop,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('功法推演 · 自创与完善'),
                    ),
                    const SizedBox(height: 12),
                    _sectionTitle('修炼设置'),
                    _panel(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('本次闭关时长'),
                        const SizedBox(height: 8),
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 4, label: Text('四时辰')),
                            ButtonSegment(value: 8, label: Text('八时辰')),
                          ],
                          selected: {_hours},
                          onSelectionChanged: _busy ? null : (value) => setState(() => _hours = value.first),
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: state.autoCultivation,
                          onChanged: _busy ? null : _toggleAutoCultivation,
                          title: const Text('闭关放置 · 自动修炼'),
                          subtitle: const Text('每推进一个世界日自动修炼四时辰，受精力与境界上限约束'),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _formation,
                          onChanged: _busy ? null : (value) => setState(() => _formation = value),
                          title: const Text('启用聚灵阵'),
                          subtitle: const Text('提升修炼环境，消耗 1 枚灵石'),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _practice,
                            icon: const Icon(Icons.self_improvement),
                            label: Text(_busy ? '正在运转周天…' : '开始修炼'),
                          ),
                        ),
                      ],
                    )),
                    const SizedBox(height: 12),
                    _panel(Text(_message, style: const TextStyle(height: 1.6))),
                    const SizedBox(height: 12),
                    const Text(
                      '修炼规则：四时辰基础修为为 25 点；根骨、功法熟练度与适配、修炼环境共同影响收益。精力限制单次修炼，境界限制每日修为，聚灵阵需要灵石。',
                      style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
    );
  }

  Widget _heroCard(PlayerCharacter player, CultivationState state, String date, String season) =>
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFF4A402C), Color(0xFF20232B), Color(0xFF171A20)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: const Color(0xFF9A8050).withValues(alpha: .6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('洞府静室', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
          const SizedBox(height: 10),
          Text(player.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          Text('${_names.realm(state.realm.index)} · ${player.title} · ${player.ageAtWorldDay(_worldDay)}岁'),
          const SizedBox(height: 12),
          Text(date, style: const TextStyle(color: Color(0xFFE0C991))),
          Text('$season季 · 精力 ${state.energy}/100', style: const TextStyle(color: Colors.white70)),
        ]),
      );

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF20232B),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF393B42)),
    ),
    child: child,
  );

  Widget _stat(String label, String value) => Expanded(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
      const SizedBox(height: 3),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  );
}
