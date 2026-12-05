import 'package:flutter/material.dart';

import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/relationship_repository.dart';
import 'domain/relationship_system.dart';
import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/society_simulation.dart';
import 'domain/world_calendar.dart';

class RelationshipPage extends StatefulWidget {
  const RelationshipPage({super.key});

  @override
  State<RelationshipPage> createState() => _RelationshipPageState();
}

class _RelationshipPageState extends State<RelationshipPage> {
  final _repository = CoreGameRepository();
  final _relationships = RelationshipRepository();
  final _inventory = GameInventoryRepository();
  final _engine = const RelationshipEngine();
  PlayerCharacter? _player;
  List<SocietyPerson> _people = const [];
  List<CharacterRelationship> _records = const [];
  int _day = 1;
  bool _loading = true;
  bool _busy = false;
  String _message = '人物关系通过交谈、协助、切磋、赠礼与冲突逐步发展；赠礼消耗行囊中的信物。';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final characters = await _repository.loadCharacters();
      final world = await _repository.loadIntegratedWorldState();
      final records = await _relationships.load();
      if (!mounted) return;
      setState(() {
        _player = characters.isEmpty ? null : characters.first;
        _people = world.society.people;
        _day = world.society.day;
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _message = '人物关系读取失败：$error';
      });
    }
  }

  CharacterRelationship _recordFor(String targetId) {
    final playerId = _player!.id;
    final ids = [playerId, targetId]..sort();
    final key = ids.join('|');
    for (final record in _records) {
      if (record.key == key) return record;
    }
    return CharacterRelationship(personAId: playerId, personBId: targetId);
  }

  Future<void> _interact(SocietyPerson target, RelationshipAction action) async {
    final player = _player;
    if (player == null || _busy) return;
    setState(() => _busy = true);
    try {
      final current = _recordFor(target.id);
      if (action == RelationshipAction.gift) {
        await _inventory.apply(InventoryChange(
          itemId: 'keepsake_token',
          delta: -1,
          sourceType: 'relationship_gift',
          sourceId: '${player.id}:${target.id}:$_day:${current.interactionsToday}',
          note: '赠礼给${target.name}',
        ));
      }
      final next = _engine.interact(
        current: current,
        action: action,
        day: _day,
        actorName: player.name,
        targetName: target.name,
      );
      final records = _records.where((item) => item.key != next.key).toList()..add(next);
      await _relationships.save(records);
      if (!mounted) return;
      setState(() {
        _records = records;
        _message = next.history.isEmpty ? '关系已更新。' : next.history.last.summary;
      });
    } catch (error) {
      if (mounted) { setState(() => _message = '互动未能完成：$error'); }
    } finally {
      if (mounted) { setState(() => _busy = false); }
    }
  }

  String _roleName(SocietyRole role) => switch (role) {
    SocietyRole.farmer => '农户',
    SocietyRole.merchant => '商人',
    SocietyRole.carrier => '行旅',
    SocietyRole.official => '官吏',
  };

  String _regionName(String id) => switch (id) {
    'river' => '河谷州',
    'harbor' => '东港',
    'northwood' => '北林郡',
    'ironridge' => '铁岭郡',
    'southplain' => '南原郡',
    'westpass' => '西陉关',
    'eastmarket' => '东市郡',
    'lakeland' => '泽湖郡',
    'capital' => '中州王畿',
    'northgrassland' => '北原草原',
    'southmarsh' => '南泽水网',
    'frontier' => '边疆屯垦',
    _ => id,
  };

  @override
  Widget build(BuildContext context) {
    final player = _player;
    return Scaffold(
      appBar: AppBar(title: const Text('人物 · 人情世故')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : player == null
              ? const Center(child: Text('请先创建人物。'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _hero(player),
                    const SizedBox(height: 12),
                    const Text('可结识人物', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (_people.isEmpty)
                      _panel(const Text('当前世界尚未载入人物。进入河谷州世界后，居民将逐步出现。'))
                    else
                      ..._people.where((person) => person.id != player.id).map((person) {
                        final relation = _recordFor(person.id);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _personCard(person, relation),
                        );
                      }),
                    const SizedBox(height: 8),
                    _panel(Text(_message, style: const TextStyle(height: 1.5))),
                    const SizedBox(height: 8),
                    const Text(
                      '关系规则：每日每对人物最多进行三次主动互动。关系不会只靠点击无限增长；世界时间、共同经历和后续事件将进一步影响关系。',
                      style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
                    ),
                  ],
                ),
    );
  }

  Widget _hero(PlayerCharacter player) {
    final date = const WorldCalendar().dateAt(_day);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF4B3D2B), Color(0xFF20232B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFF9A8050)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('缘起缘灭', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
        const SizedBox(height: 8),
        Text(player.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Text(date.display, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text('已建立关系：${_records.length}'),
      ]),
    );
  }

  Widget _personCard(SocietyPerson person, CharacterRelationship relation) => _panel(
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        CircleAvatar(
          backgroundColor: const Color(0xFF806A42),
          child: Text(person.name.substring(0, 1)),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(person.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          Text('${_roleName(person.role)} · ${_regionName(person.regionId)}',
            style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ])),
        Text(_engine.stageName(relation.stage),
          style: const TextStyle(color: Color(0xFFE0C991), fontWeight: FontWeight.bold)),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        _metric('好感', relation.affinity.toString()),
        _metric('信任', relation.trust.toString()),
        _metric('熟悉', relation.familiarity.toString()),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        _actionButton(person, '交谈', RelationshipAction.conversation),
        _actionButton(person, '切磋', RelationshipAction.sparring),
        _actionButton(person, '协助', RelationshipAction.assistance),
        _actionButton(person, '赠礼', RelationshipAction.gift),
        _actionButton(person, '冲突', RelationshipAction.conflict),
      ]),
      if (relation.history.isNotEmpty) ...[
        const Divider(height: 18),
        Text(relation.history.last.summary, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ],
    ]),
  );

  Widget _actionButton(SocietyPerson person, String label, RelationshipAction action) =>
      OutlinedButton(
        onPressed: _busy ? null : () => _interact(person, action),
        child: Text(label),
      );

  Widget _metric(String label, String value) => Expanded(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
    ],
  ));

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
