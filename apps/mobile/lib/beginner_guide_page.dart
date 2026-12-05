import 'package:flutter/material.dart';

/// 新手操作指引：只描述当前版本已经存在的功能与限制。
class BeginnerGuidePage extends StatelessWidget {
  const BeginnerGuidePage({super.key});

  static const _sections = <_GuideSection>[
    _GuideSection(
      title: '一、认识主界面',
      body: '创建角色后，主界面显示角色境界、称号、等级、当前修为、未分配属性点和世界档案数量。尚未创建角色时，不会显示虚构的修行数值。',
    ),
    _GuideSection(
      title: '二、创建人物与修行',
      body: '进入“人物·修行之路”创建唯一主角。基础修行每次获得 25 点修为；升级后获得 5 点自由属性点，可分配给体魄、灵力、攻击、防御、速度、悟性或根骨。当前试玩阶段尚未接入修行的时间与资源消耗。',
    ),
    _GuideSection(
      title: '三、选择是否建立势力',
      body: '势力不是主线必选路线。你可以保持独行，也可以建立自己的势力。当前版本支持建立势力并保存首任领袖关系；招募成员、任务贡献、资源捐献和势力升级尚未开放，因此不会提供凭空增加资源的按钮。',
    ),
    _GuideSection(
      title: '四、探索随机秘境',
      body: '点击“探索随机秘境”生成一处秘境。查看名称、生态、危险度和资源，再决定如何处理。当前显示的资源是秘境资源描述，尚未自动转化为行囊物品。',
    ),
    _GuideSection(
      title: '五、保留或摧毁秘境',
      body: '“保留秘境”会将秘境和探索奖励写入本地数据库事务；已有主角时获得 30 点修为，同一秘境不能重复领取奖励。“摧毁核心”会结束当前探索，不返还资源或发放奖励，并需要二次确认。',
    ),
    _GuideSection(
      title: '六、融合世界档案',
      body: '融合会消耗最近保存的两处秘境，生成一处新的融合秘境；两处父秘境不能单独恢复，但融合结果会保存并保留来源谱系。操作前会显示二次确认。只有两处父秘境都存在且处于已保留状态时，融合才会执行。',
    ),
    _GuideSection(
      title: '七、签到与万界行囊',
      body: '进入“累计签到”查看累计天数和里程碑奖励。已领取的签到物品会进入“万界行囊”统一库存。秘境资源目前还没有自动转化为物品。',
    ),
    _GuideSection(
      title: '八、体验万界征战',
      body: '进入“万界征战”，选择挑战层数和战术，再开始文字战斗推演。当前军队编组为演示数据，战斗奖励记录暂未接入长期存档，也不会计入主角的正式物品与成长账本。',
    ),
    _GuideSection(
      title: '九、离线与存档说明',
      body: '人物成长、势力基础数据、已保留秘境、签到状态和统一物品库存使用本地 SQLite 保存。战斗记录、完整世界状态、存档备份与跨版本迁移仍在开发中。当前版本属于开发试玩版。',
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
