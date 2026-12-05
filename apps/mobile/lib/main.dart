import 'package:flutter/material.dart';
import 'domain/dungeon.dart';
import 'domain/dungeon_forge.dart';
import 'domain/dungeon_generator.dart';
import 'domain/archive_library.dart';
import 'domain/civilization_chronicle.dart';
import 'domain/philosophy.dart';

void main() => runApp(const WandaoApp());

class WandaoApp extends StatelessWidget {
  const WandaoApp({super.key});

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
      home: const ChroniclePage(),
    );
  }
}

class ChroniclePage extends StatefulWidget {
  const ChroniclePage({super.key});

  @override
  State<ChroniclePage> createState() => _ChroniclePageState();
}

class _ChroniclePageState extends State<ChroniclePage> {
  final _generator = DungeonGenerator();
  final _forge = const DungeonForge();
  final List<Dungeon> _archives = [];
  int _seed = 20261205;
  Dungeon? _current;
  String _message = '天地初开，万道未定。你在一处古老洞府中醒来。';

  void _explore() {
    setState(() {
      _current = _generator.generate(_seed++);
      _message = '你循着灵机踏入秘境，发现一方新的天地。';
    });
  }

  void _preserve() {
    final dungeon = _current;
    if (dungeon == null) return;
    setState(() {
      _archives.add(_forge.preserve(dungeon));
      _current = null;
      _message = '秘境已纳入世界档案。日后可继续探索与经营。';
    });
  }

  void _destroy() {
    final dungeon = _current;
    if (dungeon == null) return;
    setState(() {
      _forge.destroy(dungeon);
      _current = null;
      _message = '秘境核心已破，遗留资源已记录。此操作不可撤销。';
    });
  }

  void _fuse() {
    if (_archives.length < 2) {
      setState(() => _message = '融合需要至少两处已保存的秘境。');
      return;
    }
    setState(() {
      final a = _archives.removeAt(_archives.length - 1);
      final b = _archives.removeAt(_archives.length - 1);
      _archives.add(_forge.fuse(a, b));
      _message = '两方天地的规则开始交融，新的融合界已经生成。';
    });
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
              '万界纪年 · 源初篇',
              style: TextStyle(color: Color(0xFFD7BD88), letterSpacing: 2),
            ),
            const SizedBox(height: 12),
            _panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('当前境界', style: TextStyle(color: Colors.white60)),
                  const SizedBox(height: 6),
                  const Text(
                    '凡人 · 初入尘世',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(value: 0.18, minHeight: 6),
                  const SizedBox(height: 8),
                  Text(
                    '修为 18 / 100    灵石 120    世界档案 ${_archives.length}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _panel(
              child: Text(_message, style: const TextStyle(fontSize: 16, height: 1.7)),
            ),
            const SizedBox(height: 14),
            if (dungeon != null)
              _panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dungeon.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD7BD88),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('生态：${dungeon.ecology}'),
                    Text('危险度：${dungeon.danger} / 10'),
                    Text('资源：${dungeon.resources.join('、')}'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          onPressed: _preserve,
                          child: const Text('保留秘境'),
                        ),
                        OutlinedButton(
                          onPressed: _destroy,
                          child: const Text('摧毁核心'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              FilledButton.icon(
                onPressed: _explore,
                icon: const Icon(Icons.explore_outlined),
                label: const Text('探索随机秘境'),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _fuse,
              icon: const Icon(Icons.hub_outlined),
              label: const Text('融合最近两处已保存秘境'),
            ),
            const SizedBox(height: 18),
            _knowledgeSection(),
            const SizedBox(height: 18),
            Text(
              '世界档案（${_archives.length}）',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_archives.isEmpty)
              const Text(
                '尚无保存的秘境。探索并保留一处世界，便会在此留下记录。',
                style: TextStyle(color: Colors.white54),
              )
            else
              ..._archives.reversed.map(
                (item) => _panel(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name),
                    subtitle: Text('${item.ecology} · 危险度 ${item.danger}'),
                    trailing: const Icon(Icons.bookmark_added_outlined),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _knowledgeSection() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('华夏典籍与万文明鉴',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _panel(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('华夏藏书 · 核心典籍'),
              subtitle: const Text('以中国思想与文献传统为主轴'),
              children: ArchiveLibrary.chineseCore.take(6).map((book) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(book.title),
                  subtitle: Text(book.category + '\n' + book.gameUse),
                  isThreeLine: true,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          _panel(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('诸子思想 · 治世与修身'),
              subtitle: const Text('每条道路都有收益，也有代价'),
              children: PhilosophySystem.doctrines.map((doctrine) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(doctrine.name),
                  subtitle: Text(doctrine.principle + '\n得：' +
                      doctrine.benefit + '\n失：' + doctrine.cost),
                  isThreeLine: true,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          _panel(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('华夏历史主线'),
              subtitle: const Text('从商周到秦汉，按时代理解制度演变'),
              children: CivilizationChronicle.chineseMainline.map((era) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(era.name),
                  subtitle: Text(era.periodLabel + '\n' + era.development +
                      '\n知识遗产：' + era.knowledgeLegacy),
                  isThreeLine: true,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          _panel(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('四大文明比较档案'),
              subtitle: const Text('两河、埃及、印度河与古印度；与中国主线对照'),
              children: CivilizationChronicle.comparisonCultures.map((era) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(era.name),
                  subtitle: Text(era.periodLabel + '\n' + era.development +
                      '\n史料边界：' + era.confidenceNote),
                  isThreeLine: true,
                );
              }).toList(),
            ),
          ),
        ],
      );

  Widget _panel({required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1D202A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3A3D48)),
        ),
        child: child,
      );
}
