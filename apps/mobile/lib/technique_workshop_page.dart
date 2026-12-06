import 'package:flutter/material.dart';

import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/cultivation_repository.dart';
import 'domain/cultivation_system.dart';
import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/technique_creation.dart';

class TechniqueWorkshopPage extends StatefulWidget {
  const TechniqueWorkshopPage({super.key});
  @override
  State<TechniqueWorkshopPage> createState() => _TechniqueWorkshopPageState();
}

class _TechniqueWorkshopPageState extends State<TechniqueWorkshopPage> {
  final _characters = CoreGameRepository();
  final _cultivation = CultivationRepository();
  final _inventory = GameInventoryRepository();
  final _name = TextEditingController();
  final _principle = TextEditingController(text: '以自身根骨为基，循序运转灵气');
  PlayerCharacter? _player;
  CultivationState? _state;
  TechniqueDirection _direction = TechniqueDirection.qi;
  int _materials = 0;
  int _relics = 0;
  bool _loading = true;
  bool _busy = false;
  String _message = '自创功法需要感悟积累与研究材料。初稿可能存在缺陷，必须经过长期修炼验证。';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _principle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final characters = await _characters.loadCharacters();
      if (characters.isEmpty) {
        if (mounted) { setState(() => _loading = false); }
        return;
      }
      final player = characters.first;
      var state = await _cultivation.load(player.id) ?? CultivationState(
        experience: player.experience,
        technique: const CultivationTechnique(
          id: 'starter-breathing-art',
          name: '基础吐纳诀',
          tier: 1,
          proficiency: 100,
        ),
        techniques: const [CultivationTechnique(
          id: 'starter-breathing-art',
          name: '基础吐纳诀',
          tier: 1,
          proficiency: 100,
        )],
      );
      if (state.techniques.isEmpty && state.technique != null) {
        state = state.copyWith(techniques: [state.technique!]);
      }
      final materials = await _inventory.quantity('research_material');
      final relics = await _inventory.quantity('legacy_relic');
      if (!mounted) return;
      setState(() {
        _player = player;
        _state = state;
        _materials = materials;
        _relics = relics;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
        _loading = false;
        _message = '功法资料读取失败：$error';
        });
      }
    }
  }

  Future<void> _create() async {
    final player = _player;
    final state = _state;
    if (player == null || state == null || _busy) return;
    if (_materials < 1) {
      setState(() => _message = '研究材料不足。请先通过礼包、秘境或交易获得研究材料。');
      return;
    }
    setState(() => _busy = true);
    try {
      final id = 'custom-art-${player.id}-${state.insightCount}-${state.techniques.length}';
      final result = const TechniqueCreationEngine().create(TechniqueCreationInput(
        id: id,
        name: _name.text.trim(),
        direction: _direction,
        principle: _principle.text.trim(),
        insightCount: state.insightCount,
        comprehension: player.effectiveAttributes.comprehension,
        constitution: player.effectiveAttributes.constitution,
        existingProficiency: state.technique?.proficiency ?? 0,
      ));
      await _inventory.apply(InventoryChange(
        itemId: 'research_material',
        delta: -1,
        sourceType: 'technique_creation',
        sourceId: id,
        note: '自创功法：${result.technique.name}',
      ));
      final updated = state.copyWith(
        insightCount: state.insightCount - 1,
        technique: result.technique,
        techniques: [
          ...state.techniques.where((item) => item.id != result.technique.id),
          result.technique,
        ],
      );
      await _cultivation.save(player.id, updated);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _materials -= 1;
        _message = result.summary;
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '功法创作未完成：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  Future<void> _refine() async {
    final player = _player;
    final state = _state;
    final active = state?.technique;
    if (player == null || state == null || active == null || _busy) return;
    if (_relics < 1 || state.insightCount < 1) {
      setState(() => _message = '完善功法需要 1 件传承遗物与 1 点感悟。');
      return;
    }
    setState(() => _busy = true);
    try {
      final sourceId = 'refine:${active.id}:${active.tier}:${active.proficiency}';
      final refined = active.improve(
        proficiencyGain: 600,
        tier: active.tier < 9 ? active.tier + 1 : 9,
        resolveDefect: true,
      );
      await _inventory.apply(InventoryChange(
        itemId: 'legacy_relic',
        delta: -1,
        sourceType: 'technique_refinement',
        sourceId: sourceId,
        note: '完善功法：${active.name}',
      ));
      final updated = state.copyWith(
        insightCount: state.insightCount - 1,
        technique: refined,
        techniques: [
          ...state.techniques.where((item) => item.id != refined.id),
          refined,
        ],
      );
      await _cultivation.save(player.id, updated);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _relics -= 1;
        _message = refined.defects.length < active.defects.length
            ? '功法层次提升，已修复一项缺陷。'
            : '功法层次与熟练度提升，但现有缺陷尚未满足修复条件。';
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '功法完善失败：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  Future<void> _activate(CultivationTechnique technique) async {
    final player = _player;
    final state = _state;
    if (player == null || state == null || _busy) return;
    setState(() => _busy = true);
    try {
      final updated = state.copyWith(technique: technique);
      await _cultivation.save(player.id, updated);
      if (!mounted) return;
      setState(() {
        _state = updated;
        _message = '当前修炼功法已切换为「${technique.name}」。';
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '切换功法失败：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = _player;
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('功法 · 自创推演')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : player == null || state == null
              ? const Center(child: Text('请先创建人物。'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _hero(player, state),
                    const SizedBox(height: 14),
                    const Text('创作条件', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    _panel(Column(children: [
                      _row('顿悟积累', state.insightCount.toString()),
                      _row('研究材料', _materials.toString()),
                      _row('传承遗物', _relics.toString()),
                      _row('悟性', player.effectiveAttributes.comprehension.toString()),
                      _row('根骨', player.effectiveAttributes.constitution.toString()),
                    ])),
                    const SizedBox(height: 14),
                    const Text('创建功法初稿', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TextField(
                        controller: _name,
                        maxLength: 20,
                        decoration: const InputDecoration(labelText: '自定义功法名称'),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<TechniqueDirection>(
                        value: _direction,
                        decoration: const InputDecoration(labelText: '修行方向'),
                        items: TechniqueDirection.values.map((item) =>
                          DropdownMenuItem(value: item, child: Text(item.chineseName))).toList(),
                        onChanged: _busy ? null : (value) {
                          if (value != null) setState(() => _direction = value);
                        },
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _principle,
                        minLines: 2,
                        maxLines: 3,
                        maxLength: 80,
                        decoration: const InputDecoration(labelText: '核心理念与运转思路'),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _create,
                          icon: const Icon(Icons.auto_awesome),
                          label: Text(_busy ? '正在推演…' : '消耗 1 点感悟与 1 份材料，形成初稿'),
                        ),
                      ),
                    ])),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _refine,
                      icon: const Icon(Icons.auto_fix_high),
                      label: const Text('传承遗物 · 完善当前功法'),
                    ),
                    const SizedBox(height: 14),
                    const Text('已掌握功法', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    _panel(state.techniques.isEmpty
                      ? const Text('尚未记录功法。')
                      : Column(children: state.techniques.map((technique) =>
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(technique.name),
                          subtitle: Text('${technique.source} · ${technique.direction} · 第${technique.tier}层 · 熟练度 ${technique.proficiency}'),
                          trailing: technique.id == state.technique?.id
                            ? const Icon(Icons.check_circle, color: Color(0xFFD7BD88))
                            : TextButton(
                                onPressed: _busy ? null : () => _activate(technique),
                                child: const Text('设为主修'),
                              ),
                        )).toList())),
                    const SizedBox(height: 12),
                    _panel(Text(_message, style: const TextStyle(height: 1.5))),
                    const SizedBox(height: 8),
                    const Text(
                      '功法品质由感悟积累、悟性、根骨和已有修炼经验共同决定。缺陷不会被隐藏；后续通过修炼、顿悟和验证逐步完善。',
                      style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
    );
  }

  Widget _hero(PlayerCharacter player, CultivationState state) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      gradient: const LinearGradient(
        colors: [Color(0xFF4D412F), Color(0xFF20232B)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF9A8050)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('问道推演 · 以悟成法', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
      const SizedBox(height: 8),
      Text(player.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
      Text('${player.realm} · ${player.title}'),
      const SizedBox(height: 8),
      Text('当前主修：${state.technique?.name ?? '无'}'),
    ]),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.white60))),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  );

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF20232B),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF393B42)),
    ),
    child: child,
  );
}
