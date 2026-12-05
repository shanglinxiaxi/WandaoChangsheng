import 'package:flutter/material.dart';

class UpdatePage extends StatelessWidget {
  const UpdatePage({super.key});

  static const _updates = <_UpdateEntry>[
    _UpdateEntry(
      version: '世界系统重构',
      date: '2026-12-05',
      items: [
        '统一世界纪年与河谷州时间推进，人物年龄随世界日期增长。',
        '修行收益开始读取根骨、悟性、功法熟练度、环境、精力与每日境界上限。',
        '顿悟与功法熟练度联动，修炼记录保存在本机。',
        '行囊礼包增加内容预览、开启与原子奖励入账。',
        '势力页面展示组织等级、成员名册、声望与库房。',
        '战斗战术记录改为完整中文叙述。',
      ],
    ),
    _UpdateEntry(
      version: '世界事务基础',
      date: '2026-12-05',
      items: [
        '世界时间片采用统一事务结算，保留幂等回执。',
        '河谷州人口、家庭、土地、生产、市场与财政模型逐步接入世界事务。',
        '建设项目、合同、资源与事件记录进入统一世界结算流程。',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('更新与公告')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [Color(0xFF59482D), Color(0xFF24262C), Color(0xFF171A20)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: const Color(0xFF9A8050)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('万道长生', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
              SizedBox(height: 6),
              Text('版本记录 · 开发公告', style: TextStyle(color: Color(0xFFE0C991), letterSpacing: 2)),
              SizedBox(height: 12),
              Text('本地存档优先。每次更新保留人物、物品、势力与世界事务记录。'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final update in _updates) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(update.version, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Text(update.date, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF20232B),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF393B42)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: update.items.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline, size: 18, color: Color(0xFFD7BD88)),
                    const SizedBox(width: 9),
                    Expanded(child: Text(item, style: const TextStyle(height: 1.45))),
                  ],
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],
        const Text(
          '说明：页面展示的是本开发分支纳入的版本变更。尚未完成的系统不会标记为已上线；正式试玩包以通过完整检查的构建为准。',
          style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
        ),
      ],
    ),
  );
}

class _UpdateEntry {
  const _UpdateEntry({required this.version, required this.date, required this.items});
  final String version;
  final String date;
  final List<String> items;
}
