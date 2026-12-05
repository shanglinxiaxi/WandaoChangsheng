import 'package:flutter/material.dart';

/// 新手操作指引：只描述当前版本已经存在的功能与限制。
class BeginnerGuidePage extends StatelessWidget {
  const BeginnerGuidePage({super.key});

  static const _sections = <_GuideSection>[
    _GuideSection(
      title: '一、认识主界面',
      body: '主界面展示当前境界、修为、灵石和世界档案数量。下方入口分别进入累计签到、万界行囊、秘境探索、万界征战与知识档案。',
    ),
    _GuideSection(
      title: '二、领取每日签到',
      body: '进入“累计签到”，查看累计签到天数与里程碑。达到对应天数后，点击可领取的奖励。奖励会进入“万界行囊”统一物品库。',
    ),
    _GuideSection(
      title: '三、探索随机秘境',
      body: '点击“探索随机秘境”生成一处秘境。查看秘境名称、生态、危险度和资源，再决定如何处理。',
    ),
    _GuideSection(
      title: '四、保留或摧毁秘境',
      body: '“保留秘境”会把当前秘境加入本次运行中的世界档案；“摧毁核心”会结束当前秘境。摧毁属于不可逆操作，确认前请谨慎。当前版本的秘境档案尚未接入长期存档，退出应用后可能丢失。',
    ),
    _GuideSection(
      title: '五、查看万界行囊',
      body: '在主界面打开“万界行囊”，查看已经入账的物品。签到奖励已接入本地 SQLite 统一库存；其他玩法的物品奖励仍在逐步接入。',
    ),
    _GuideSection(
      title: '六、体验万界征战',
      body: '进入“万界征战”，选择挑战层数和战术，再开始文字战斗推演。可以阅读战报并再次挑战。当前军队编组为演示数据，战斗奖励记录暂未接入长期存档。',
    ),
    _GuideSection(
      title: '七、离线与存档说明',
      body: '签到状态和统一物品库存使用本地数据库保存。秘境档案、角色成长和征战记录的完整存档、备份与恢复仍在开发中。正式版本完成前，请勿把当前原型当作完整存档版本。',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('新手操作指引')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            '从主界面开始，逐步了解当前版本的操作方式。',
            style: TextStyle(fontSize: 16, height: 1.6),
          ),
          const SizedBox(height: 12),
          ..._sections.map((section) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  initiallyExpanded: section == _sections.first,
                  title: Text(section.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  childrenPadding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(section.body,
                          style: const TextStyle(height: 1.65)),
                    ),
                  ],
                ),
              )),
          const SizedBox(height: 8),
          const Text(
            '提示：当前为开发内测阶段。功能状态与正式版可能不同，请以应用内实际显示为准。',
            style: TextStyle(color: Colors.white60, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _GuideSection {
  const _GuideSection({required this.title, required this.body});
  final String title;
  final String body;
}
