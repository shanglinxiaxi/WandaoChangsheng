// This page uses explicit concatenation to keep the simple UI strings readable.
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'package:flutter/material.dart';
import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/faction.dart';

class CharacterPage extends StatefulWidget {
  const CharacterPage({super.key});
  @override
  State<CharacterPage> createState() => _CharacterPageState();
}
class _CharacterPageState extends State<CharacterPage> {
  final repo = CoreGameRepository();
  PlayerCharacter? player;
  bool loading = true;
  bool busy = false;
  String message = '角色数据保存在本机。';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final all = await repo.loadCharacters();
      if (!mounted) return;
      setState(() { player = all.isEmpty ? null : all.first; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; message = '读取失败：' + e.toString(); }); }
  }
  Future<void> _create() async {
    if (busy) return;
    setState(() => busy = true);
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('创建修行者'),
          content: TextField(
            controller: controller,
            maxLength: 12,
            autofocus: true,
            decoration: const InputDecoration(labelText: '角色姓名'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                controller.text.trim(),
              ),
              child: const Text('创建'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;
      final character = PlayerCharacter(
        id: 'player-' + DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
      );
      await repo.createCharacterIfEmpty(character);
      if (mounted) {
        setState(() {
          player = character;
          message = '角色已创建并保存。';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = '角色创建失败，未覆盖已有存档：$error');
      }
    } finally {
      controller.dispose();
      if (mounted) setState(() => busy = false);
    }
  }
  Future<void> _train() async {
    final p = player;
    if (p == null || busy) return;
    setState(() => busy = true);
    try {
      final next = p.gainExperience(25);
      await repo.saveCharacter(next);
      if (mounted) {
        setState(() {
          player = next;
          message = next.level > p.level
              ? '突破成功，获得 5 点属性点。'
              : '修行完成，获得 25 点修为。';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = '修行结果未能保存，角色数据未更新：$error');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  Future<void> _allocate(String key, String label) async {
    final p = player;
    if (p == null || busy || p.unspentAttributePoints < 1) return;
    setState(() => busy = true);
    try {
      final next = p.allocateAttribute(key);
      await repo.saveCharacter(next);
      if (mounted) {
        setState(() {
          player = next;
          message = '已将 1 点分配给' + label;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = '属性分配未能保存，原属性保持不变：$error');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final p = player;
    return Scaffold(appBar: AppBar(title: const Text('人物 · 修行之路')), body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      if (p == null) ...[const Text('天地初开，你尚未留下姓名。创建角色，开始修行。'), const SizedBox(height: 12), FilledButton(onPressed: busy ? null : _create, child: const Text('创建角色'))]
      else ...[
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: Theme.of(context).textTheme.headlineSmall), Text(p.realm + ' · ' + p.title),
          Text('等级 ' + p.level.toString() + '   修为 ' + p.experience.toString() + '/' + p.experienceToNextLevel.toString()),
          const SizedBox(height: 8), LinearProgressIndicator(value: p.experience / p.experienceToNextLevel),
          Text('可分配属性点：' + p.unspentAttributePoints.toString())
        ]))),
        const Text('属性分配', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        _attr('体魄', 'vitality', p.baseAttributes.vitality, p), _attr('灵力', 'spirit', p.baseAttributes.spirit, p),
        _attr('攻击', 'attack', p.baseAttributes.attack, p), _attr('防御', 'defense', p.baseAttributes.defense, p),
        _attr('速度', 'speed', p.baseAttributes.speed, p), _attr('悟性', 'comprehension', p.baseAttributes.comprehension, p),
        _attr('根骨', 'constitution', p.baseAttributes.constitution, p),
        FilledButton.icon(onPressed: busy ? null : _train, icon: const Icon(Icons.self_improvement), label: const Text('静心修行 · 获得 25 修为'))
      ],
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(message)))
    ]));
  }
  Widget _attr(String label, String key, int value, PlayerCharacter p) => Card(child: ListTile(title: Text(label), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
    Text(value.toString()), IconButton(onPressed: !busy && p.unspentAttributePoints > 0 ? () => _allocate(key, label) : null, icon: const Icon(Icons.add_circle_outline))
  ])));
}

class FactionPage extends StatefulWidget {
  const FactionPage({super.key});
  @override
  State<FactionPage> createState() => _FactionPageState();
}
class _FactionPageState extends State<FactionPage> {
  final repo = CoreGameRepository();
  PlayerCharacter? player;
  Faction? faction;
  bool loading = true;
  bool busy = false;
  String message = '势力不是主线必选项。玩家可以独行，也可以建立自己的组织。';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final all = await repo.loadCharacters();
      final p = all.isEmpty ? null : all.first;
      final f = p?.factionId == null ? null : await repo.loadFaction(p!.factionId!);
      if (mounted) setState(() { player = p; faction = f; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; message = '读取失败：' + e.toString(); }); }
  }
  Future<void> _found() async {
    if (busy) return;
    final character = player;
    if (character == null) {
      setState(() => message = '请先创建人物。');
      return;
    }
    if (character.factionId != null) {
      setState(() => message = '当前人物已有势力归属。');
      return;
    }

    setState(() => busy = true);
    final controller = TextEditingController();
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('建立势力'),
          content: TextField(
            controller: controller,
            maxLength: 16,
            decoration: const InputDecoration(labelText: '势力名称'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                controller.text.trim(),
              ),
              child: const Text('建立'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;

      final id = 'faction-' + DateTime.now().microsecondsSinceEpoch.toString();
      final faction = Faction(
        id: id,
        name: name,
        type: FactionType.sect,
        members: {
          character.id: FactionMember(
            characterId: character.id,
            rank: FactionRank.leader,
          ),
        },
      );
      final updatedCharacter = character.copyWith(factionId: id);
      await repo.createFactionForCharacter(faction, character);
      if (mounted) {
        setState(() {
          this.faction = faction;
          player = updatedCharacter;
          message = '势力建立成功，你已成为首任领袖。';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => message = '势力未建立，人物归属未改变：$error');
      }
    } finally {
      controller.dispose();
      if (mounted) setState(() => busy = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final f = faction;
    return Scaffold(appBar: AppBar(title: const Text('势力 · 万道同盟')), body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      if (player == null) const Card(child: ListTile(title: Text('尚无人物'), subtitle: Text('先创建人物，再建立势力。')))
      else if (f == null && player!.factionId != null)
        const Card(child: ListTile(
          leading: Icon(Icons.warning_amber_rounded),
          title: Text('势力存档不完整'),
          subtitle: Text('人物记录了势力归属，但对应势力档案不存在。为避免重复建派或覆盖数据，已暂时锁定建派操作。'),
        ))
      else if (f == null) ...[
        const Card(child: ListTile(title: Text('独行阶段'), subtitle: Text('不加入势力也可以继续修行与探索。'))),
        FilledButton(onPressed: busy ? null : _found, child: const Text('建立自己的势力'))
      ]
      else ...[
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.name, style: Theme.of(context).textTheme.headlineSmall), Text('等级 ' + f.level.toString() + ' · 声望 ' + f.reputation.toString()),
          Text('成员 ' + f.members.length.toString() + ' · 领袖 ' + f.leaderId),
          ...f.resources.entries.map((e) => Text(e.key + '：' + e.value.toString())),
          Text('个人贡献：' + (f.members[player!.id]?.contribution ?? 0).toString()),
          const SizedBox(height: 8),
          const Text('当前版本尚未接入真实任务与资源捐献，暂不提供虚构的贡献或资源领取操作。', style: TextStyle(color: Colors.white60))
        ]))),
      ],
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(message)))
    ]));
  }
}
