// This page uses explicit concatenation to keep the simple UI strings readable.
// ignore_for_file: prefer_interpolation_to_compose_strings
import 'package:flutter/material.dart';
import 'cultivation_page.dart';
import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';
import 'domain/game_inventory.dart';
import 'domain/game_inventory_repository.dart';
import 'domain/faction_progression.dart';
import 'domain/character.dart';
import 'domain/core_game_repository.dart';
import 'domain/faction.dart';
import 'domain/world_transaction_engine.dart';

class CharacterPage extends StatefulWidget {
  const CharacterPage({super.key});
  @override
  State<CharacterPage> createState() => _CharacterPageState();
}
class _CharacterPageState extends State<CharacterPage> {
  final repo = CoreGameRepository();
  PlayerCharacter? player;
  ProgressionNames names = const ProgressionNames();
  int worldDay = 1;
  bool loading = true;
  bool busy = false;
  String message = '角色数据保存在本机。';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final results = await Future.wait([repo.loadCharacters(), repo.loadIntegratedWorldState(), ProgressionNamesRepository().load()]);
      final all = results[0] as List<PlayerCharacter>;
      final world = results[1] as IntegratedWorldState;
      final loadedNames = results[2] as ProgressionNames;
      if (!mounted) return;
      setState(() { player = all.isEmpty ? null : all.first; names = loadedNames; worldDay = world.society.day; loading = false; });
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
      if (mounted) { setState(() => busy = false); }
    }
  }
  Future<void> _renameCharacter() async {
    final current = player;
    if (current == null || busy) return;
    final controller = TextEditingController(text: current.name);
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('修改人物姓名'),
          content: TextField(controller: controller, maxLength: 12, autofocus: true,
            decoration: const InputDecoration(labelText: '中文姓名或自定义名称')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('保存')),
          ],
        ),
      );
      if (name == null || name.isEmpty || name == current.name) return;
      setState(() => busy = true);
      final updated = current.copyWith(name: name);
      await repo.saveCharacter(updated);
      if (mounted) setState(() { player = updated; message = '人物姓名已更新。'; });
    } catch (error) {
      if (mounted) { setState(() => message = '姓名修改失败：$error'); }
    } finally {
      controller.dispose();
      if (mounted) { setState(() => busy = false); }
    }
  }
  Future<void> _openCultivation() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const CultivationPage()),
    );
    await _load();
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
      if (mounted) { setState(() => busy = false); }
    }
  }
  @override
  Widget build(BuildContext context) {
    final p = player;
    return Scaffold(appBar: AppBar(title: const Text('人物 · 修行之路')), body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      if (p == null) ...[const Text('天地初开，你尚未留下姓名。创建角色，开始修行。'), const SizedBox(height: 12), FilledButton(onPressed: busy ? null : _create, child: const Text('创建角色'))]
      else ...[
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(p.name, style: Theme.of(context).textTheme.headlineSmall)), IconButton(tooltip: '修改姓名', onPressed: busy ? null : _renameCharacter, icon: const Icon(Icons.edit_outlined))]), Text(names.realm(names.realmIndex(p.realm)) + ' · ' + p.title + ' · ' + p.ageAtWorldDay(worldDay).toString() + '岁'),
          Text('等级 ' + p.level.toString() + '   修为 ' + p.experience.toString() + '/' + p.experienceToNextLevel.toString()),
          const SizedBox(height: 8), LinearProgressIndicator(value: p.experience / p.experienceToNextLevel),
          Text('可分配属性点：' + p.unspentAttributePoints.toString())
        ]))),
        const Text('属性分配', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        _attr('体魄', 'vitality', p.baseAttributes.vitality, p), _attr('灵力', 'spirit', p.baseAttributes.spirit, p),
        _attr('攻击', 'attack', p.baseAttributes.attack, p), _attr('防御', 'defense', p.baseAttributes.defense, p),
        _attr('速度', 'speed', p.baseAttributes.speed, p), _attr('悟性', 'comprehension', p.baseAttributes.comprehension, p),
        _attr('根骨', 'constitution', p.baseAttributes.constitution, p),
        FilledButton.icon(onPressed: busy ? null : _openCultivation, icon: const Icon(Icons.self_improvement), label: const Text('进入修行洞府 · 吐纳与功法'))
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
  final namesRepository = ProgressionNamesRepository();
  final inventory = GameInventoryRepository();
  final progression = const FactionProgressionEngine();
  ProgressionNames names = const ProgressionNames();
  PlayerCharacter? player;
  Faction? faction;
  List<PlayerCharacter> characters = const [];
  bool loading = true;
  bool busy = false;
  String message = '势力将由人物、成员、资源、声望和世界事件共同发展。';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final results = await Future.wait([repo.loadCharacters(), namesRepository.load()]);
      final all = results[0] as List<PlayerCharacter>;
      final loadedNames = results[1] as ProgressionNames;
      final p = all.isEmpty ? null : all.first;
      final f = p?.factionId == null ? null : await repo.loadFaction(p!.factionId!);
      if (mounted) {
        setState(() {
        player = p;
        faction = f;
        characters = all;
        names = loadedNames;
        loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; message = '读取失败：$e'; });
    }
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
    var selectedType = FactionType.sect;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('建立势力'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  maxLength: 16,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '自定义势力名称'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<FactionType>(
                  value: selectedType,
                  decoration: const InputDecoration(labelText: '组织类型'),
                  items: FactionType.values.map((type) => DropdownMenuItem(
                    value: type, child: Text(_typeName(type)),
                  )).toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => selectedType = value);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('取消')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('建立')),
            ],
          ),
        ),
      );
      final name = controller.text.trim();
      if (confirmed != true || name.isEmpty) return;
      final id = 'faction-${DateTime.now().microsecondsSinceEpoch}';
      final created = Faction(
        id: id,
        name: name,
        type: selectedType,
        members: {
          character.id: FactionMember(
            characterId: character.id,
            rank: FactionRank.leader,
          ),
        },
      );
      await repo.createFactionForCharacter(created, character);
      if (mounted) {
        setState(() {
          faction = created;
          player = character.copyWith(factionId: id);
          message = '势力已建立，人物已进入势力并担任首任宗主。';
        });
      }
    } catch (error) {
      if (mounted) { setState(() => message = '势力未建立，人物归属未改变：$error'); }
    } finally {
      controller.dispose();
      if (mounted) { setState(() => busy = false); }
    }
  }

  Future<void> _rename() async {
    final current = faction;
    if (current == null || busy) return;
    final controller = TextEditingController(text: current.name);
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('修改势力名称'),
          content: TextField(controller: controller, maxLength: 16,
            decoration: const InputDecoration(labelText: '势力名称')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('保存名称')),
          ],
        ),
      );
      if (name == null || name.isEmpty || name == current.name) return;
      setState(() => busy = true);
      final updated = current.copyWith(name: name);
      await repo.saveFaction(updated);
      if (mounted) setState(() { faction = updated; message = '势力名称已更新。'; });
    } catch (error) {
      if (mounted) { setState(() => message = '名称修改失败：$error'); }
    } finally {
      controller.dispose();
      if (mounted) { setState(() => busy = false); }
    }
  }

  Future<void> _donateSpiritStone() async {
    final current = faction;
    final character = player;
    if (current == null || character == null || busy) return;
    final member = current.members[character.id];
    if (member == null) {
      setState(() => message = '只有势力成员可以向库房捐献。');
      return;
    }
    setState(() => busy = true);
    try {
      final sourceId = 'faction-donation:${current.id}:${character.id}:${member.contribution}';
      await inventory.apply(InventoryChange(
        itemId: 'spirit_stone',
        delta: -1,
        sourceType: 'faction_contribution',
        sourceId: sourceId,
        note: '向${current.name}捐献灵石',
      ));
      final contributed = current
          .changeResource('spirit_stone', 1)
          .contribute(character.id, 1)
          .copyWith(reputation: current.reputation + 1);
      final evaluated = progression.evaluate(contributed).faction;
      await repo.saveFaction(evaluated);
      if (!mounted) return;
      setState(() {
        faction = evaluated;
        message = '捐献成功：库房增加 1 枚灵石，个人贡献与势力声望各增加 1。';
      });
    } catch (error) {
      if (mounted) { setState(() => message = '捐献未能完成：$error'); }
    } finally {
      if (mounted) { setState(() => busy = false); }
    }
  }

  String _typeName(FactionType type) => switch (type) {
    FactionType.sect => '宗门',
    FactionType.clan => '家族',
    FactionType.nation => '王朝',
    FactionType.guild => '商会',
    FactionType.alliance => '联盟',
    FactionType.civilization => '文明',
  };

  String _rankName(FactionRank rank) {
    if (rank == FactionRank.leader) {
      return switch (faction?.type ?? FactionType.sect) {
        FactionType.sect => '宗主',
        FactionType.clan => '族长',
        FactionType.nation => '君主',
        FactionType.guild => '会长',
        FactionType.alliance => '盟主',
        FactionType.civilization => '共主',
      };
    }
    return switch (rank) {
      FactionRank.member => names.factionRank(0),
      FactionRank.elite => names.factionRank(1),
      FactionRank.elder => names.factionRank(2),
      FactionRank.deputyLeader => names.factionRank(3),
      FactionRank.leader => names.factionRank(4),
    };
  }

  String _characterName(String id) {
    for (final item in characters) {
      if (item.id == id) return item.name;
    }
    return '待载入人物';
  }

  String _resourceName(String id) => switch (id) {
    'spirit_stone' => '灵石',
    'grain' => '粮食',
    'wood' => '木材',
    'stone' => '石材',
    'herbs' => '灵草',
    _ => id,
  };

  @override
  Widget build(BuildContext context) {
    final f = faction;
    final members = f?.members.values.toList() ?? <FactionMember>[];
    members.sort((a, b) => b.rank.index.compareTo(a.rank.index));
    return Scaffold(
      appBar: AppBar(
        title: const Text('万道同盟 · 势力中枢'),
        actions: [
          if (f != null)
            IconButton(
              tooltip: '修改势力名称',
              onPressed: busy ? null : _rename,
              icon: const Icon(Icons.edit_outlined),
            ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (player == null)
                  _panel(const ListTile(
                    title: Text('尚无修行者'),
                    subtitle: Text('先创建人物，再建立或加入势力。'),
                  ))
                else if (f == null && player!.factionId != null)
                  _panel(const ListTile(
                    leading: Icon(Icons.warning_amber_rounded),
                    title: Text('势力存档不完整'),
                    subtitle: Text('人物记录了势力归属，但势力档案不存在。为保护存档，暂不允许重复建派。'),
                  ))
                else if (f == null) ...[
                  _banner('独行之路', '尚未加入任何势力。可以继续独行，也可以创建自己的组织。'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: busy ? null : _found,
                    icon: const Icon(Icons.account_balance_outlined),
                    label: const Text('创建自己的势力'),
                  ),
                ] else ...[
                  _factionBanner(f),
                  const SizedBox(height: 12),
                  _section('势力总览'),
                  _panel(Column(children: [
                    _infoRow('组织类型', _typeName(f.type)),
                    _infoRow('势力等级', '${f.level} · ${names.factionGrade((f.level - 1).clamp(0, 6))}'),
                    _infoRow('发展积分', progression.evaluate(f).score.toString()),
                    _infoRow('下级门槛', progression.evaluate(f).nextThreshold.toString()),
                    _infoRow('当前声望', f.reputation.toString()),
                    _infoRow('成员人数', f.members.length.toString()),
                    _infoRow('建立纪日', f.foundedAtDay.toString()),
                    _infoRow('首领', _characterName(f.leaderId) + ' · ' + _rankName(FactionRank.leader)),
                  ])),
                  const SizedBox(height: 12),
                  _section('成员名册'),
                  _panel(Column(children: members.map((member) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFF806A42),
                        child: Text(_characterName(member.characterId).substring(0, 1)),
                      ),
                      title: Text(_characterName(member.characterId)),
                      subtitle: Text('${_rankName(member.rank)} · 贡献 ${member.contribution}'),
                      trailing: Text(member.rank == FactionRank.leader ? '掌印' : '成员',
                        style: const TextStyle(color: Color(0xFFD7BD88))),
                    )).toList())),
                  const SizedBox(height: 12),
                  _section('势力库房'),
                  _panel(f.resources.isEmpty
                    ? const Text('库房暂时没有资源。后续将接入交易、任务、捐献与生产的真实入账。')
                    : Column(children: f.resources.entries.map((entry) =>
                        _infoRow(_resourceName(entry.key), entry.value.toString())).toList())),
                  const SizedBox(height: 12),
                  _section('组织管理'),
                  _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('当前可查看组织身份、成员、声望和库房。职位晋升、弟子招募、部门分工、领地经营、外交与势力战争将分别接入真实规则，不使用虚构按钮。'),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: busy ? null : _rename,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('自定义势力名称'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: busy ? null : _donateSpiritStone,
                      icon: const Icon(Icons.volunteer_activism),
                      label: const Text('捐献 1 枚灵石 · 增加贡献与声望'),
                    ),
                  ])),
                ],
                const SizedBox(height: 12),
                _panel(Text(message, style: const TextStyle(height: 1.5))),
              ],
            ),
    );
  }

  Widget _factionBanner(Faction f) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(
        colors: [Color(0xFF51432D), Color(0xFF25262B), Color(0xFF171A20)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF9B8050).withValues(alpha: .6)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_typeName(f.type), style: const TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
      const SizedBox(height: 8),
      Text(f.name, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
      const SizedBox(height: 5),
      Text('${names.factionGrade((f.level - 1).clamp(0, 6))} · 第${f.level}级',
        style: const TextStyle(color: Colors.white70)),
    ]),
  );

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );

  Widget _banner(String title, String subtitle) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xFF24262C),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF8D754A)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Text(subtitle, style: const TextStyle(color: Colors.white70)),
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

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.white60))),
      Flexible(child: Text(value, textAlign: TextAlign.end,
        style: const TextStyle(fontWeight: FontWeight.w600))),
    ]),
  );
}
