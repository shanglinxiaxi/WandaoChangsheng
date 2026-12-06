import 'package:flutter/material.dart';

import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';

class NamingSettingsPage extends StatefulWidget {
  const NamingSettingsPage({super.key});
  @override
  State<NamingSettingsPage> createState() => _NamingSettingsPageState();
}

class _NamingSettingsPageState extends State<NamingSettingsPage> {
  final _repository = ProgressionNamesRepository();
  final _era = TextEditingController(text: '万道纪元');
  List<TextEditingController> _regions = [];
  List<TextEditingController> _realms = [];
  List<TextEditingController> _stages = [];
  List<TextEditingController> _grades = [];
  List<TextEditingController> _ranks = [];
  bool _loading = true;
  bool _saving = false;
  String _message = '境界名称与势力等级名称互相独立，修改只影响显示，不会改变底层数值与规则。';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _era.dispose();
    for (final list in [_regions, _realms, _stages, _grades, _ranks]) {
      for (final controller in list) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  List<TextEditingController> _controllers(List<String> values) =>
      values.map((value) => TextEditingController(text: value)).toList();

  Future<void> _load() async {
    try {
      final names = await _repository.load();
      if (!mounted) return;
      setState(() {
        _era.text = names.eraName;
        _regions = _controllers(names.regionNames);
        _realms = _controllers(names.realmNames);
        _stages = _controllers(names.realmStageNames);
        _grades = _controllers(names.factionGradeNames);
        _ranks = _controllers(names.factionRankNames);
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
        _loading = false;
        _message = '名称设定读取失败：$error';
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final groups = [_regions, _realms, _stages, _grades, _ranks];
    if (groups.any((group) => group.any((controller) => controller.text.trim().isEmpty))) {
      setState(() => _message = '名称不能为空，请补全所有等级名称。');
      return;
    }
    setState(() => _saving = true);
    try {
      final names = ProgressionNames(
        eraName: _era.text.trim(),
        regionNames: _regions.map((item) => item.text.trim()).toList(),
        realmNames: _realms.map((item) => item.text.trim()).toList(),
        realmStageNames: _stages.map((item) => item.text.trim()).toList(),
        factionGradeNames: _grades.map((item) => item.text.trim()).toList(),
        factionRankNames: _ranks.map((item) => item.text.trim()).toList(),
      );
      await _repository.save(names);
      if (mounted) { setState(() => _message = '名称设定已保存。重新打开人物、修行与势力页面即可显示新名称。'); }
    } catch (error) {
      if (mounted) { setState(() => _message = '保存失败：$error'); }
    } finally {
      if (mounted) { setState(() => _saving = false); }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('名称设定 · 自定义等级')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _hero(),
            const SizedBox(height: 12),
            _panel(TextField(
              controller: _era,
              maxLength: 16,
              decoration: const InputDecoration(labelText: '世界纪年名称'),
            )),
            _group('世界地名', '十二个主要地区的显示名称，NPC与市场会引用这些名称。', _regions),
            _group('人物境界', '从凡俗到仙位，独立于人物等级数值。', _realms),
            _group('境界阶段', '每个大境界内部的阶段名称。', _stages),
            _group('势力等级', '势力发展使用自己的等级序列，不与人物境界共用。', _grades),
            _group('势力职位', '不同势力类型会将首领职位显示为宗主、族长、盟主等。', _ranks),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: Text(_saving ? '保存中…' : '保存自定义名称'),
              ),
            ),
            const SizedBox(height: 10),
            _panel(Text(_message, style: const TextStyle(height: 1.5))),
          ],
        ),
  );

  Widget _hero() => Container(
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
    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('自定义世界称谓', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
      SizedBox(height: 8),
      Text('等级由规则决定，名称由你定义。', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      SizedBox(height: 6),
      Text('不会修改境界突破条件、势力成长数值或人物属性。'),
    ]),
  );

  Widget _group(String title, String subtitle, List<TextEditingController> controllers) =>
      _panel(ExpansionTile(
        initiallyExpanded: title == '人物境界',
        tilePadding: EdgeInsets.zero,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
        children: [
          for (var i = 0; i < controllers.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: controllers[i],
                maxLength: 12,
                decoration: InputDecoration(
                  labelText: '第${i + 1}级名称',
                  counterText: '',
                ),
              ),
            ),
        ],
      ));

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF20232B),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF393B42)),
    ),
    child: child,
  );
}
