import 'package:flutter/material.dart';

import 'domain/progression_names.dart';
import 'domain/progression_names_repository.dart';

class ProgressionNamesPage extends StatefulWidget {
  const ProgressionNamesPage({super.key});
  @override
  State<ProgressionNamesPage> createState() => _ProgressionNamesPageState();
}

class _ProgressionNamesPageState extends State<ProgressionNamesPage> {
  final _repository = ProgressionNamesRepository();
  late final List<TextEditingController> _realms;
  late final List<TextEditingController> _stages;
  late final List<TextEditingController> _factions;
  late final List<TextEditingController> _ranks;
  bool _loading = true;
  bool _saving = false;
  String _message = '境界、境界阶段、势力等级与职位名称分别独立设置，不改变底层等级数值。';

  @override
  void initState() {
    super.initState();
    _realms = [];
    _stages = [];
    _factions = [];
    _ranks = [];
    _load();
  }

  @override
  void dispose() {
    for (final list in [_realms, _stages, _factions, _ranks]) {
      for (final controller in list) { controller.dispose(); }
    }
    super.dispose();
  }

  void _fill(List<TextEditingController> target, List<String> values) {
    for (final controller in target) { controller.dispose(); }
    target
      ..clear()
      ..addAll(values.map((value) => TextEditingController(text: value)));
  }

  Future<void> _load() async {
    try {
      final names = await _repository.load();
      if (!mounted) return;
      setState(() {
        _fill(_realms, names.realmNames);
        _fill(_stages, names.realmStageNames);
        _fill(_factions, names.factionGradeNames);
        _fill(_ranks, names.factionRankNames);
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _message = '读取名称设定失败：$error'; });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final groups = [_realms, _stages, _factions, _ranks];
    if (groups.any((group) => group.any((item) => item.text.trim().isEmpty))) {
      setState(() => _message = '名称不能为空，请检查所有等级。');
      return;
    }
    if (groups.any((group) => group.map((item) => item.text.trim()).toSet().length != group.length)) {
      setState(() => _message = '同一组等级名称不能重复。');
      return;
    }
    setState(() => _saving = true);
    try {
      await _repository.save(ProgressionNames(
        realmNames: _realms.map((item) => item.text.trim()).toList(),
        realmStageNames: _stages.map((item) => item.text.trim()).toList(),
        factionGradeNames: _factions.map((item) => item.text.trim()).toList(),
        factionRankNames: _ranks.map((item) => item.text.trim()).toList(),
      ));
      if (mounted) setState(() => _message = '名称设定已保存。原有等级数值、人物存档和势力成员关系不变。');
    } catch (error) {
      if (mounted) setState(() => _message = '保存失败：$error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _group(String title, String subtitle, List<TextEditingController> controllers) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 10),
            for (var i = 0; i < controllers.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: controllers[i],
                  decoration: InputDecoration(
                    labelText: '第${i + 1}级',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('世界称号设定')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _group('人物境界', '十个独立境界名称', _realms),
            _group('境界阶段', '初期、中期、后期、圆满等四个阶段', _stages),
            _group('势力等级', '七个独立势力发展等级', _factions),
            _group('势力职位', '五个独立组织职位称号', _ranks),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? '保存中…' : '保存自定义名称'),
            ),
            const SizedBox(height: 10),
            Text(_message, style: const TextStyle(color: Colors.white70, height: 1.5)),
          ],
        ),
  );
}
