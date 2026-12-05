import 'package:flutter/material.dart';

import 'domain/core_game_repository.dart';
import 'domain/valley_world_engine.dart';

class ValleyCampaignPage extends StatefulWidget {
  const ValleyCampaignPage({super.key, this.repository});

  final CoreGameRepository? repository;

  @override
  State<ValleyCampaignPage> createState() => _ValleyCampaignPageState();
}

class _ValleyCampaignPageState extends State<ValleyCampaignPage> {
  late final CoreGameRepository _repository;
  ValleyWorldState? _state;
  List<Map<String, Object?>> _ledger = [];
  List<Map<String, Object?>> _events = [];
  bool _loading = true;
  bool _busy = false;
  String _message = '河谷州的仓廪、粮价与地方秩序，正等待你的第一个决定。';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? CoreGameRepository();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await _repository.loadValleyWorldState();
      final ledger = await _repository.loadValleyLedger();
      final events = await _repository.loadValleyEvents();
      if (!mounted) return;
      setState(() {
        _state = state;
        _ledger = ledger;
        _events = events;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _message = '河谷州存档读取失败：$error';
        });
      }
    }
  }

  Future<void> _act(ValleyActionType action) async {
    if (_busy || _state == null) return;
    setState(() => _busy = true);
    try {
      final id = 'hegu-${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final result = await _repository.settleValleyAction(
        actionId: id,
        action: action,
      );
      final ledger = await _repository.loadValleyLedger();
      final events = await _repository.loadValleyEvents();
      if (!mounted) return;
      setState(() {
        _state = result.state;
        _ledger = ledger;
        _events = events;
        _message = result.summary;
      });
    } catch (error) {
      if (mounted) setState(() => _message = '行动未结算，世界状态未改变：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _lesson {
    final step = _state?.tutorialStep ?? 0;
    switch (step) {
      case 0:
        return '第一课：观察粮食、官库、仓储、粮价与地方秩序。先理解现状，再选择行动。';
      case 1:
        return '第二课：行动会消耗一天和一点精力。只有成功结算的行动才会推进世界时间。';
      case 2:
        return '第三课：生产不会自动变成库存。先收获，再把田间粮食转入仓廪。';
      case 3:
        return '第四课：运输会消耗官库资金；只有运到市场的粮食才能交易。';
      case 4:
        return '第五课：贸易收入进入官库，税粮来自人口征收；征收也会影响地方秩序。';
      case 5:
        return '第六课：赈济同时消耗官库资金与仓廪粮食，改善地方秩序。';
      default:
        return '入门操作已完成。你可以继续经营河谷州；后续版本将逐步加入人口迁徙、制度、外交和政权事件。';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('史海长河 · 河谷州')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : state == null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_message),
                ))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      '第一章 · 丰年与仓廪',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text('原创历史模拟切片 · 当前仅模拟粮食、财政、仓储、价格与地方秩序'),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('河谷州 · 第${state.day}日',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            _metric('粮食库存', '${state.grain} / ${state.granaryCapacity} 石'),
                            _metric('官库资金', '${state.treasury} 两'),
                            _metric('粮食市价', '${state.grainPrice} 两 / 石'),
                            _metric('地方秩序', '${state.order} / 100'),
                            _metric('行动精力', '${state.actorEnergy}'),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('新手互动引导', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text(_lesson),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(value: state.tutorialStep / 4),
                            Text('已完成操作阶段：${state.tutorialStep} / 4'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('选择一项行动', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _actionButton('组织收储', '最多入仓 30 石；库存增加会影响粮价', ValleyActionType.harvest),
                    _actionButton('修建仓廪', '消耗 20 两官库资金，仓储上限增加 50 石', ValleyActionType.buildGranary),
                    _actionButton('开放粮食贸易', '出售 20 石粮食，按当前市价取得收入', ValleyActionType.openTrade),
                    _actionButton('拨粮赈济', '消耗 10 石粮食与 15 两资金，改善地方秩序', ValleyActionType.relief),
                    _actionButton('休整一日', '推进一天，恢复 5 点行动精力；精力满时不可重复休整', ValleyActionType.rest),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(_message),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('资源账本', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    if (_ledger.isEmpty)
                      const Text('尚无资源变动。完成一项行动后，账本会记录来源与数量。')
                    else
                      ..._ledger.reversed.take(12).map((row) => ListTile(
                            dense: true,
                            title: Text('${row['resource']}  ${(row['delta'] as int) > 0 ? '+' : ''}${row['delta']}'),
                            subtitle: Text('第${row['day']}日 · 行动 ${row['action_id']}'),
                          )),
                    const SizedBox(height: 12),
                    const Text('世界事件记录', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    if (_events.isEmpty)
                      const Text('尚未发生事件。')
                    else
                      ..._events.reversed.take(8).map((row) => ListTile(
                            dense: true,
                            title: Text('第${row['day']}日 · ${row['event_type']}'),
                            subtitle: Text(row['payload'].toString()),
                          )),
                    const SizedBox(height: 16),
                    const Text('规则说明：切换页面不会推进时间；只有成功保存的行动推进一天。行动失败不扣资源、不消耗精力、不生成事件。当前版本没有自动人口增长、粮食消耗或季节变化，避免未实现的模拟被误认为真实运行。',
                        style: TextStyle(color: Colors.white60)),
                  ],
                ),
    );
  }

  Widget _metric(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.bold))],
        ),
      );

  Widget _actionButton(String title, String detail, ValleyActionType action) =>
      Card(
        child: ListTile(
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          enabled: !_busy,
          onTap: _busy ? null : () => _act(action),
        ),
      );
}
