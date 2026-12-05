import 'dart:math';

import 'package:flutter/material.dart';
import 'domain/dungeon.dart';
import 'domain/dungeon_forge.dart';
import 'domain/dungeon_generator.dart';
import 'domain/battle_arena.dart';
import 'domain/battle_reward_ledger.dart';
import 'domain/battle_history_repository.dart';
import 'sign_in_page.dart';
import 'inventory_page.dart';
import 'beginner_guide_page.dart';
import 'core_pages.dart';
import 'domain/core_game_repository.dart';
import 'domain/character.dart';
import 'domain/world_transaction_engine.dart';
import 'domain/world_calendar.dart';
import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';
import 'domain/cultivation_service.dart';
import 'beginner_journey_page.dart';
import 'valley_campaign_page.dart';
import 'cultivation_page.dart';
import 'update_page.dart';
import 'market_page.dart';
import 'dungeon_adventure_page.dart';
import 'relationship_page.dart';
import 'naming_settings_page.dart';

void main() => runApp(const WandaoApp());

class WandaoApp extends StatelessWidget {
  const WandaoApp({super.key, this.repository});

  final CoreGameRepository? repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '万道长生',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB99A62),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF11131A),
        useMaterial3: true,
      ),
      home: ChroniclePage(repository: repository),
    );
  }
}

class ChroniclePage extends StatefulWidget {
  const ChroniclePage({super.key, this.repository});

  final CoreGameRepository? repository;

  @override
  State<ChroniclePage> createState() => _ChroniclePageState();
}

class _ChroniclePageState extends State<ChroniclePage> {
  late final CoreGameRepository _repository;
  final _generator = DungeonGenerator();
  final _forge = const DungeonForge();
  final List<Dungeon> _archives = [];
  PlayerCharacter? _player;
  IntegratedWorldState? _integratedState;
  int _worldDay = 1;
  ProgressionNames _names = const ProgressionNames();
  Dungeon? _current;
  bool _loadingWorld = true;
  bool _savingWorldAction = false;
  String _message = '天地初开，万道未定。你在一处古老洞府中醒来。';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? CoreGameRepository();
    _loadArchives();
  }

  Future<void> _loadArchives() async {
    try {
      final results = await Future.wait([
        _repository.loadDungeons(),
        _repository.loadCharacters(),
        _repository.loadIntegratedWorldState(),
        ProgressionNamesRepository().load(),
      ]);
      final saved = results[0] as List<Dungeon>;
      final characters = results[1] as List<PlayerCharacter>;
      final integrated = results[2] as IntegratedWorldState;
      final names = results[3] as ProgressionNames;
      if (!mounted) return;
      setState(() {
        _archives
          ..clear()
          ..addAll(saved.where(
            (item) => item.disposition == DungeonDisposition.preserved,
          ));
        _current = saved.where((item) =>
          item.disposition == DungeonDisposition.unexplored && item.entered && !item.rewardClaimed).lastOrNull;
        _player = characters.isEmpty ? null : characters.first;
        _integratedState = integrated;
        _worldDay = integrated.society.day;
        _names = names;
        _loadingWorld = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadingWorld = false;
          _message = '读取本地世界存档失败：$error';
        });
      }
    }
  }

  Future<void> _advanceDay() async {
    if (_loadingWorld || _savingWorldAction) return;
    setState(() => _savingWorldAction = true);
    try {
      final initial = _integratedState ?? await _repository.loadIntegratedWorldState();
      final result = await _repository.executeIntegratedWorldTick(
        tickId: 'player-day-${DateTime.now().microsecondsSinceEpoch}',
        initialState: initial,
        intents: const [],
        advanceDay: true,
      );
      var summary = result.summaries.isEmpty
          ? '世界时间已推进。'
          : result.summaries.join('；');
      final characters = await _repository.loadCharacters();
      PlayerCharacter? updatedPlayer;
      if (characters.isNotEmpty) {
        try {
          updatedPlayer = await CultivationService().processWorldDay(
            player: characters.first,
            day: result.state.society.day,
          );
          if (updatedPlayer != null) summary += ' 自动闭关修炼已结算。';
        } catch (error) {
          summary += ' 自动修炼结算稍后重试：$error';
        }
      }
      if (!mounted) return;
      setState(() {
        _integratedState = result.state;
        _worldDay = result.state.society.day;
        if (updatedPlayer != null) _player = updatedPlayer;
        _message = summary;
      });
    } catch (error) {
      if (mounted) setState(() => _message = '世界时间推进失败：$error');
    } finally {
      if (mounted) setState(() => _savingWorldAction = false);
    }
  }

  void _explore() {
    if (_loadingWorld || _savingWorldAction) return;
    final random = Random.secure();
    late int seed;
    do {
      seed = random.nextInt(0x7fffffff);
    } while (_archives.any(
      (archive) => archive.id == 'dungeon-${seed.toRadixString(16)}',
    ));
    setState(() {
      _current = _generator.generate(seed);
      _message = '你循着灵机踏入秘境，发现一方新的天地。';
    });
  }

  Future<void> _enterDungeon() async {
    final dungeon = _current;
    final player = _player;
    if (dungeon == null || player == null || _loadingWorld || _savingWorldAction) return;
    final updated = await Navigator.of(context).push<Dungeon>(
      MaterialPageRoute<Dungeon>(
        builder: (_) => DungeonAdventurePage(dungeon: dungeon, player: player),
      ),
    );
    if (!mounted || updated == null) return;
    final characters = await _repository.loadCharacters();
    setState(() {
      _player = characters.isEmpty ? null : characters.first;
      if (updated.rewardClaimed) {
        _archives.removeWhere((item) => item.id == updated.id);
        _archives.add(updated);
        _current = null;
      } else {
        _current = updated;
      }
      _message = updated.rewardClaimed
          ? '秘境探索完成，档案已保存。'
          : '已离开秘境，探索进度已保留。';
    });
  }

  Future<void> _destroy() async {
    final dungeon = _current;
    if (dungeon == null || _loadingWorld || _savingWorldAction) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认摧毁秘境核心？'),
        content: Text(
          '「${dungeon.name}」将从当前探索中放弃。此操作不可撤销，当前版本不会返还资源或发放奖励。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('再考虑一下'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认摧毁'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _current?.id != dungeon.id) return;
    try {
      final destroyed = _forge.destroy(dungeon);
      await _repository.saveDungeon(destroyed);
      if (!mounted) return;
      setState(() {
        _current = null;
        _message = '已放弃「${dungeon.name}」。本次未产生资源回收或人物奖励。';
      });
    } catch (error) {
      if (mounted) setState(() => _message = '放弃秘境失败：$error');
    }
  }

  Future<void> _fuse() async {
    if (_loadingWorld || _savingWorldAction || _archives.length < 2) {
      if (mounted && _archives.length < 2) {
        setState(() => _message = '融合需要至少两处已保存的秘境。');
      }
      return;
    }
    final a = _archives[_archives.length - 1];
    final b = _archives[_archives.length - 2];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认融合两处秘境？'),
        content: Text(
          '「${a.name}」与「${b.name}」将被消耗，生成一处新秘境。父秘境无法单独恢复，融合结果会保留两者的来源记录。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('确认融合'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _savingWorldAction) return;
    if (!_archives.any((item) => item.id == a.id) ||
        !_archives.any((item) => item.id == b.id)) {
      setState(() => _message = '秘境档案已发生变化，请重新选择融合对象。');
      return;
    }
    setState(() => _savingWorldAction = true);
    try {
      final fused = _forge.fuse(a, b);
      await _repository.replaceDungeonsWithFusion(
        [a.id, b.id],
        fused,
      );
      if (!mounted) return;
      setState(() {
        _archives.removeWhere((item) => item.id == a.id || item.id == b.id);
        _archives.add(fused);
        _message = '两处父秘境已消耗，融合界已保存；来源谱系已保留。';
      });
    } catch (error) {
      if (mounted) {
        setState(() => _message = '融合未完成，原有秘境未被消耗：$error');
      }
    } finally {
      if (mounted) setState(() => _savingWorldAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dungeon = _current;
    return Scaffold(
      appBar: AppBar(
        title: const Text('万道长生'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '世界档案',
            onPressed: () => setState(
              () => _message = '当前保存的世界：${_archives.length}',
            ),
            icon: const Icon(Icons.auto_stories_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              '万道长生 · 修行世界',
              style: TextStyle(color: Color(0xFFD7BD88), letterSpacing: 2),
            ),
            const SizedBox(height: 12),
            _worldTimePanel(),
            const SizedBox(height: 14),
            _panel(
              child: _loadingWorld
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('当前修行者', style: TextStyle(color: Colors.white60)),
                        const SizedBox(height: 6),
                        Text(
                          _player == null ? '尚未创建角色' : '${_names.realm(_names.realmIndex(_player!.realm))} · ${_player!.title}',
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: _player == null ? 0 : (_player!.experience / _player!.experienceToNextLevel).clamp(0.0, 1.0),
                          minHeight: 6,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _player == null
                              ? '创建角色后，这里会显示真实成长数据。秘境档案 ${_archives.length}'
                              : '年龄 ${_player!.ageAtWorldDay(_worldDay)}岁 · 等级 ${_player!.level} · 修为 ${_player!.experience}/${_player!.experienceToNextLevel} · 属性点 ${_player!.unspentAttributePoints} · 秘境档案 ${_archives.length}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 18),
            _sectionHeader('修行与人物', '成长、功法、关系与师承'),
            _characterEntry(),
            const SizedBox(height: 8),
            _cultivationEntry(),
            const SizedBox(height: 8),
            _relationshipEntry(),
            const SizedBox(height: 18),
            _sectionHeader('行囊与交易', '物品使用、礼包开启、区域市场'),
            _inventoryEntry(),
            const SizedBox(height: 8),
            _marketEntry(),
            const SizedBox(height: 8),
            _signInEntry(),
            const SizedBox(height: 18),
            _sectionHeader('探索与征战', '秘境、遗迹、演武与跨界挑战'),
            _journeyEntry(),
            const SizedBox(height: 8),
            _battleEntry(),
            const SizedBox(height: 18),
            _sectionHeader('势力与世界', '组织经营、地区发展与世界事务'),
            _factionEntry(),
            const SizedBox(height: 8),
            _historyCampaignEntry(),
            const SizedBox(height: 18),
            _sectionHeader('系统', '玩法指引与版本更新'),
            _guideEntry(),
            const SizedBox(height: 8),
            _namingEntry(),
            const SizedBox(height: 8),
            _updateEntry(),
            const SizedBox(height: 8),
            _namingEntry(),
            const SizedBox(height: 12),
            _panel(child: Text(_message, style: const TextStyle(fontSize: 15, height: 1.6))),
            const SizedBox(height: 14),
            if (dungeon != null)
              _panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dungeon.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFFD7BD88))),
                    const SizedBox(height: 8),
                    Text('生态：${dungeon.ecology}'),
                    Text('危险度：${dungeon.danger} / 10'),
                    Text('探索进度：${dungeon.exploredStages} / 5'),
                    Text('资源：${dungeon.resources.join('、')}'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _loadingWorld || _savingWorldAction ? null : _enterDungeon,
                          icon: const Icon(Icons.explore),
                          label: Text(dungeon.entered ? '继续探索' : '进入秘境'),
                        ),
                        OutlinedButton(
                          onPressed: _loadingWorld || _savingWorldAction ? null : _destroy,
                          child: const Text('放弃秘境'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              FilledButton.icon(
                onPressed: _loadingWorld || _savingWorldAction ? null : _explore,
                icon: const Icon(Icons.explore_outlined),
                label: const Text('探索随机秘境'),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadingWorld || _savingWorldAction ? null : _fuse,
              icon: const Icon(Icons.hub_outlined),
              label: const Text('融合最近两处已保存秘境'),
            ),
            const SizedBox(height: 18),
            Text('世界档案（${_archives.length}）', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (_archives.isEmpty)
              const Text('尚无保存的秘境。完成核心探索后，秘境会进入世界档案。', style: TextStyle(color: Colors.white54))
            else
              ..._archives.reversed.map((item) => _panel(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.name),
                  subtitle: Text('${item.ecology} · 危险度 ${item.danger} · 已探索 ${item.exploredStages}/5层'),
                  trailing: const Icon(Icons.bookmark_added_outlined),
                ),
              )),
          ]
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, String subtitle) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              width: 3,
              height: 28,
              decoration: BoxDecoration(
                color: const Color(0xFFD7BD88),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _cultivationEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.self_improvement, color: Color(0xFFD7BD88)),
          title: const Text('修行 · 洞府问道'),
          subtitle: const Text('打坐吐纳、根骨加成、功法熟练、聚灵阵与顿悟'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CultivationPage()),
          ),
        ),
      );

  Widget _namingEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.translate, color: Color(0xFFD7BD88)),
          title: const Text('世界称谓 · 自定义名称'),
          subtitle: const Text('人物境界、境界阶段、势力等级与职位名称'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const NamingSettingsPage()),
          ),
        ),
      );

  Widget _updateEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.system_update_alt, color: Color(0xFFD7BD88)),
          title: const Text('更新与公告'),
          subtitle: const Text('查看版本记录、系统调整与开发进度'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const UpdatePage()),
          ),
        ),
      );

  Widget _signInEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_month, color: Color(0xFFD7BD88)),
          title: const Text('累计签到 · 长伴万界'),
          subtitle: const Text('永久累计天数，领取阶段纪念奖励'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SignInPage()),
          ),
        ),
      );

  Widget _marketEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.storefront_outlined, color: Color(0xFFD7BD88)),
          title: const Text('万界交易 · 河谷集市'),
          subtitle: const Text('发布买卖订单、查看订单簿、管理账户与交易流水'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const MarketPage()),
          ),
        ),
      );

  Widget _inventoryEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.backpack_outlined,
              color: Color(0xFFD7BD88)),
          title: const Text('万界行囊 · 统一物品库'),
          subtitle: const Text('查看签到及其他玩法共享的物品库存'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const InventoryPage()),
          ),
        ),
      );


  Widget _journeyEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.route_outlined, color: Color(0xFFD7BD88)),
          title: const Text('源初篇 · 入世引导'),
          subtitle: const Text('从创建角色开始，完成基础操作后自由探索'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const BeginnerJourneyPage()),
          ),
        ),
      );


  Widget _historyCampaignEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.account_balance_outlined,
              color: Color(0xFFD7BD88)),
          title: Text('世界 · ${_names.regionName('river')}'),
          subtitle: Text('${_names.regionName('river')}的人口、土地、市场、财政与建设共同演化'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ValleyCampaignPage(repository: _repository),
            ),
          ),
        ),
      );

  Widget _characterEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline, color: Color(0xFFD7BD88)),
          title: const Text('人物 · 修行之路'),
          subtitle: const Text('创建角色、修行升级、自由分配属性'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CharacterPage()),
            );
            await _loadArchives();
          },
        ),
      );

  Widget _relationshipEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.people_alt_outlined, color: Color(0xFFD7BD88)),
          title: const Text('人物关系 · 人情世故'),
          subtitle: const Text('交谈、切磋、协助与冲突，关系随经历发展'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const RelationshipPage()),
          ),
        ),
      );

  Widget _factionEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.flag_outlined, color: Color(0xFFD7BD88)),
          title: const Text('势力 · 万道同盟'),
          subtitle: const Text('独行或建立势力，管理贡献与资源'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const FactionPage()),
          ),
        ),
      );

  Widget _guideEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.menu_book_outlined,
              color: Color(0xFFD7BD88)),
          title: const Text('新手操作指引'),
          subtitle: const Text('了解签到、探索、行囊与征战的基本操作'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
                builder: (_) => const BeginnerGuidePage()),
          ),
        ),
      );

  Widget _battleEntry() => _panel(
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.shield_outlined, color: Color(0xFFD7BD88)),
          title: const Text('万界征战 · 演武挑战'),
          subtitle: const Text('选择战术，与智能军阵进行可重复推演'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const BattlePage()),
          ),
        ),
      );

  Widget _worldTimePanel() {
    final date = WorldCalendar(eraName: _names.eraName).dateAt(_worldDay);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B382B), Color(0xFF1C2028), Color(0xFF171A20)],
        ),
        border: Border.all(color: const Color(0xFF8E774C).withValues(alpha: .55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('天地纪年', style: TextStyle(color: Color(0xFFD9C18D), letterSpacing: 2)),
          const SizedBox(height: 6),
          Text(date.display, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${date.season}季 · 世界第$_worldDay日', style: const TextStyle(color: Colors.white60)),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _loadingWorld || _savingWorldAction ? null : _advanceDay,
              icon: const Icon(Icons.wb_sunny_outlined),
              label: const Text('推进一日 · 结算世界事务'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) => Material(
        color: const Color(0xFF1D202A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF3A3D48)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      );
}

class BattlePage extends StatefulWidget {
  const BattlePage({super.key});

  @override
  State<BattlePage> createState() => _BattlePageState();
}

class _BattlePageState extends State<BattlePage> {
  final _arena = const BattleArena();
  final _rewardLedger = BattleRewardLedger();
  final _historyRepository = BattleHistoryRepository();
  List<SavedBattleRecord> _history = const [];
  int _worldDay = 1;
  bool _saving = false;
  BattleRewardQuote? _rewardQuote;
  BattleTactic _tactic = BattleTactic.flanking;
  int _stage = 1;
  int _attempt = 0;
  BattleResult? _result;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final results = await Future.wait([
        _historyRepository.load(),
        CoreGameRepository().loadIntegratedWorldState(),
      ]);
      if (!mounted) return;
      setState(() {
        _history = results[0] as List<SavedBattleRecord>;
        _worldDay = (results[1] as IntegratedWorldState).society.day;
      });
    } catch (_) {
      // A damaged history projection must not block the battle simulator.
    }
  }

  static const _army = BattleSide(
    name: '玩家演武队',
    tactic: BattleTactic.flanking,
    units: [
      BattleUnit(name: '剑卫', attack: 24, defense: 15, health: 120, speed: 9),
      BattleUnit(name: '术士', attack: 28, defense: 8, health: 85, speed: 7),
      BattleUnit(name: '医者', attack: 12, defense: 12, health: 95, speed: 5),
    ],
  );

  Future<void> _startBattle() async {
    if (_saving) return;
    setState(() => _saving = true);
    final attempt = _attempt + 1;
    final result = _arena.resolve(
      seed: DateTime.now().microsecondsSinceEpoch ^ attempt,
      stage: _stage,
      player: BattleSide(
        name: _army.name,
        units: _army.units,
        tactic: _tactic,
      ),
    );
    final quote = result.outcome == BattleOutcome.victory
        ? _rewardLedger.recordVictory(stage: _stage, baseReward: result.reward)
        : null;
    final record = SavedBattleRecord(
      id: 'battle:$_worldDay:$attempt:${result.seed}',
      day: _worldDay,
      result: result,
      playerTactic: _tactic,
    );
    if (mounted) {
      setState(() {
        _attempt = attempt;
        _result = result;
        _rewardQuote = quote;
      });
    }
    try {
      await _historyRepository.append(record);
      final history = await _historyRepository.load();
      if (mounted) setState(() => _history = history);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('战斗已完成，但战报未能写入本机存档：$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _outcomeLabel(BattleOutcome outcome) {
    switch (outcome) {
      case BattleOutcome.victory:
        return '挑战胜利';
      case BattleOutcome.defeat:
        return '挑战失败';
      case BattleOutcome.draw:
        return '战局未分胜负';
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('万界征战 · 演武挑战')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('选择战术，观察敌方应对，再根据战报调整策略。'),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('挑战层数：第$_stage重',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Slider(
                    value: _stage.toDouble(),
                    min: 1,
                    max: 20,
                    divisions: 19,
                    label: '$_stage',
                    onChanged: (value) => setState(() {
                      _stage = value.round();
                      _result = null;
                    }),
                  ),
                  DropdownButtonFormField<BattleTactic>(
                    value: _tactic,
                    decoration: const InputDecoration(labelText: '本次战术'),
                    items: BattleTactic.values.map((tactic) {
                      return DropdownMenuItem(
                        value: tactic,
                        child: Text(_tacticName(tactic)),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() {
                      if (value != null) _tactic = value;
                      _result = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  const Text('参战编组：剑卫、术士、医者'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _startBattle,
                      icon: const Icon(Icons.sports_martial_arts),
                      label: Text(_saving ? '正在推演并保存战报…' : '开始智能推演'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (result != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_outcomeLabel(result.outcome),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('回合：${result.rounds}  |  敌方战术：${_tacticName(result.enemyTactic)}'),
                    Text('己方剩余兵力：${result.playerRemainingHealth}'),
                    Text('敌方剩余兵力：${result.enemyRemainingHealth}'),
                    if (_rewardQuote != null) ...[
                      Text('本次奖励：${_rewardQuote!.finalReward} 演武点'),
                      Text(_rewardQuote!.exemptionApplied
                          ? '本次触发豁免：奖励不受递减影响'
                          : '本关第${_rewardQuote!.attemptNumber}次胜利 · 奖励倍率 ${_rewardQuote!.multiplierPercent}%'),
                    ] else
                      const Text('本次奖励：0 演武点（失败或平局）'),
                    const Divider(),
                    const Text('战斗记录', style: TextStyle(fontWeight: FontWeight.bold)),
                    ...result.log.map((entry) => Container(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF20232B),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF393B42)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Text('第${entry.round}回合', style: const TextStyle(color: Color(0xFFE0C991), fontWeight: FontWeight.bold)),
                                const SizedBox(width: 8),
                                Expanded(child: Text(entry.actor, style: const TextStyle(color: Colors.white70))),
                                Text('伤害 ${entry.damage}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ]),
                              const SizedBox(height: 5),
                              Text(_localizedBattleDescription(entry.description), style: const TextStyle(height: 1.45)),
                            ],
                          ),
                        )),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _startBattle,
                      child: const Text('再次挑战（重新推演）'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const SizedBox(height: 12),
          const Text('历次战报', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            const Text('尚无战斗记录。每次推演完成后，结果与逐回合战报会写入本地存档。', style: TextStyle(color: Colors.white60))
          else
            ..._history.take(20).map((record) => Card(
              child: ExpansionTile(
                title: Text('第${record.day}日 · 第${record.result.stage}重 · ${_outcomeLabel(record.result.outcome)}'),
                subtitle: Text('我方${_tacticName(record.playerTactic)} · 敌方${_tacticName(record.result.enemyTactic)} · ${record.result.rounds}回合'),
                children: [
                  ListTile(
                    title: Text('我方余力 ${record.result.playerRemainingHealth} · 敌方余力 ${record.result.enemyRemainingHealth}'),
                    subtitle: Text('演武点奖励 ${record.result.reward}'),
                  ),
                  ...record.result.log.map((entry) => ListTile(
                    dense: true,
                    title: Text('第${entry.round}回合 · ${entry.actor}'),
                    subtitle: Text(_localizedBattleDescription(entry.description)),
                    trailing: Text('-${entry.damage}'),
                  )),
                ],
              ),
            )),
          const SizedBox(height: 8),
          const Text(
            '战报包含世界纪日、挑战层级、双方战术、回合伤害与结算结果，最多保留最近 100 场。',
            style: TextStyle(color: Colors.white60, fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _localizedBattleDescription(String source) {
    var text = source;
    const replacements = {
      'assault': '强攻',
      'defense': '固守',
      'flanking': '侧翼迂回',
      'ambush': '伏击',
      'formation': '阵法推进',
    };
    for (final entry in replacements.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }
    if (text.contains('发动攻势') && !text.contains('我方采用')) {
      text = '我方发动攻势，$text';
    }
    if (text.contains('组织反击') && !text.contains('敌方采用')) {
      text = '敌方组织反击，$text';
    }
    return text;
  }

  String _tacticName(BattleTactic tactic) {
    switch (tactic) {
      case BattleTactic.assault:
        return '强攻';
      case BattleTactic.defense:
        return '固守';
      case BattleTactic.flanking:
        return '侧翼迂回';
      case BattleTactic.ambush:
        return '伏击';
      case BattleTactic.formation:
        return '阵法推进';
    }
  }
}
