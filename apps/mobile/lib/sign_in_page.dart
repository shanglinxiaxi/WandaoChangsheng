import 'package:flutter/material.dart';

import 'domain/sign_in_calendar.dart';
import 'domain/sign_in_local_store.dart';
import 'domain/sign_in_reward_catalog.dart';
import 'domain/sign_in_state.dart';
import 'domain/sign_in_service.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _store = SignInLocalStore();
  SignInSnapshot? _snapshot;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final snapshot = await _store.load();
      if (mounted) setState(() => _snapshot = snapshot);
    } catch (_) {
      if (mounted) setState(() => _message = '读取签到存档失败，请重试。');
    }
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _store.signIn(DateTime.now());
      final snapshot = await _store.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _message = switch (result.result) {
          SignInResult.success => '签到成功，累计天数已永久增加。',
          SignInResult.alreadySignedToday => '今天已经签到，明天再来即可。累计天数不会减少。',
          SignInResult.clockMovedBackwards => '检测到日期异常，本次未增加累计天数。',
        };
      });
    } catch (_) {
      if (mounted) setState(() => _message = '签到保存失败，未确认成功，请稍后重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _claim(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final milestone = await _store.claim(id);
      final snapshot = await _store.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _message = milestone == null
            ? '该奖励暂不可领取或已经领取。'
            : '已领取：${milestone.title}，奖励已存入本地物品库存。';
      });
    } catch (_) {
      if (mounted) setState(() => _message = '奖励入账失败，领取记录未确认，请重试。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final state = snapshot?.state ?? const SignInState();
    final todayKey = SignInCalendar.dateKey(DateTime.now());
    final signedToday = state?.lastSignInDate == todayKey;
    final next = state == null ? null : SignInRewardCatalog.next(state.totalDays);
    final progress = next == null || state == null
        ? 1.0
        : (state.totalDays / next.days).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: const Text('累计签到 · 长伴万界')),
      body: snapshot == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('累计签到天数', style: TextStyle(color: Colors.white60)),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${state.totalDays}',
                              style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold,
                                  color: Color(0xFFD7BD88))),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 7, left: 6),
                            child: Text('天 · 永不重置'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(state.lastSignInDate == null
                          ? '尚未签到'
                          : '最近签到：${state.lastSignInDate}'),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy || signedToday ? null : _signIn,
                          icon: Icon(signedToday ? Icons.check_circle : Icons.calendar_today),
                          label: Text(_busy ? '处理中…' : signedToday ? '今日已签到' : '立即签到'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('漏签不会扣除天数，也不会清空历史累计。', 
                          style: TextStyle(color: Colors.white60)),
                    ],
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 10),
                  _panel(child: Text(_message!)),
                ],
                const SizedBox(height: 14),
                _panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('下一份长期纪念', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (next == null)
                        const Text('全部初始里程碑已达成。累计天数仍会继续增长。')
                      else ...[
                        Text('${next.title} · 第${next.days}天'),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: progress, minHeight: 7),
                        const SizedBox(height: 6),
                        Text('还差 ${next.days - state.totalDays} 天'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('累计里程碑', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                ...SignInRewardCatalog.milestones.map((milestone) {
                  final reached = state.totalDays >= milestone.days;
                  final claimed = state.claimedMilestoneIds.contains(milestone.id);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _panel(
                      child: Row(
                        children: [
                          Icon(
                            claimed ? Icons.verified : reached ? Icons.card_giftcard : Icons.lock_outline,
                            color: claimed ? Colors.greenAccent : const Color(0xFFD7BD88),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${milestone.title} · ${milestone.days}天',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text(milestone.description,
                                    style: const TextStyle(color: Colors.white60)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (claimed)
                            const Text('已领取', style: TextStyle(color: Colors.greenAccent))
                          else if (reached)
                            FilledButton.tonal(
                              onPressed: _busy ? null : () => _claim(milestone.id),
                              child: const Text('领取'),
                            )
                          else
                            const Text('未达成', style: TextStyle(color: Colors.white38)),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                const Text('已入账物品', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                _panel(
                  child: snapshot.inventory.isEmpty
                      ? const Text('暂无签到奖励入账。')
                      : Column(
                          children: snapshot.inventory.entries.map((entry) =>
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(_rewardName(entry.key)),
                              trailing: Text('× ${entry.value}',
                                  style: const TextStyle(color: Color(0xFFD7BD88))),
                            ),
                          ).toList(),
                        ),
                ),
              ],
            ),
    );
  }

  String _rewardName(String key) {
    const names = {
      'starter_supply': '启程补给',
      'cultivation_supply': '修炼补给',
      'seed_bundle': '培育种子包',
      'research_material': '研究材料',
      'cosmetic_token': '外观凭证',
      'companion_supply': '伙伴补给',
      'keepsake_token': '纪念收藏凭证',
      'exploration_clue': '探索线索',
      'anniversary_token': '周年纪念凭证',
      'title_token': '称号凭证',
      'legacy_relic': '传承遗物',
    };
    return names[key] ?? key;
  }

  Widget _panel({required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF1D202A),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFF3A3D48)),
    ),
    child: child,
  );
}
