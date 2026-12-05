import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core_pages.dart';

class BeginnerJourneyPage extends StatefulWidget {
  const BeginnerJourneyPage({super.key});
  @override
  State<BeginnerJourneyPage> createState() => _BeginnerJourneyPageState();
}
class _BeginnerJourneyPageState extends State<BeginnerJourneyPage> {
  static const _key = 'beginner_journey_completed_v1';
  bool completed = false;
  bool loading = true;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() { completed = prefs.getBool(_key) ?? false; loading = false; });
  }
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
    if (mounted) setState(() => completed = true);
  }
  Future<void> _reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    if (mounted) setState(() => completed = false);
  }
  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: const Text('源初篇 · 入世引导')), body: loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(padding: const EdgeInsets.all(16), children: [
        const Text('这不是一条必须照做的任务线，而是一份可随时离开的入门路线。完成基础操作后，你可以自由选择修行、探索、征战或独行。'),
        const SizedBox(height: 12),
        Card(child: ListTile(leading: const Icon(Icons.person_outline), title: const Text('第一步：留下姓名'), subtitle: const Text('创建你的第一个角色。人物是世界行动的主体。'), trailing: const Icon(Icons.chevron_right), onTap: () => _open(const CharacterPage()))),
        Card(child: ListTile(leading: const Icon(Icons.self_improvement), title: const Text('第二步：尝试修行'), subtitle: const Text('在人物页面进行修行，获得修为；升级后可分配属性点。'), trailing: const Icon(Icons.chevron_right), onTap: () => _open(const CharacterPage()))),
        Card(child: ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('第三步：选择自己的道路'), subtitle: const Text('势力是可选路线。可以建立组织，也可以继续独行。'), trailing: const Icon(Icons.chevron_right), onTap: () => _open(const FactionPage()))),
        Card(child: ListTile(leading: const Icon(Icons.explore_outlined), title: const Text('第四步：走出洞府'), subtitle: const Text('回到主界面探索秘境，观察危险、生态与资源，再决定保留或放弃。'))),
        const SizedBox(height: 12),
        if (!completed)
          FilledButton.icon(onPressed: _finish, icon: const Icon(Icons.check_circle_outline), label: const Text('我已了解，可以自由探索'))
        else ...[
          const Card(child: ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('入门引导已完成'), subtitle: Text('引导不会限制后续玩法，你可以随时回来查看。'))),
          OutlinedButton(onPressed: _reset, child: const Text('重新查看入门引导'))
        ],
        const SizedBox(height: 8),
        const Text('提示：当前版本先提供人物成长、势力基础操作与秘境探索原型。更多主线事件、装备功法、完整战斗和世界存档仍在开发中。', style: TextStyle(color: Colors.white60)),
      ]));
  }
}
