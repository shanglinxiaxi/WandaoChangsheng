enum PhilosophySchool { confucian, daoist, mohist, legalist, yinYang }

class PhilosophyDoctrine {
  const PhilosophyDoctrine({
    required this.school,
    required this.name,
    required this.principle,
    required this.benefit,
    required this.cost,
    required this.gameplayTags,
  });

  final PhilosophySchool school;
  final String name;
  final String principle;
  final String benefit;
  final String cost;
  final List<String> gameplayTags;
}

class PhilosophySystem {
  static const doctrines = <PhilosophyDoctrine>[
    PhilosophyDoctrine(
      school: PhilosophySchool.confucian,
      name: '儒家·仁礼并行',
      principle: '以仁义、礼序、教育和责任维系共同体。',
      benefit: '提升信任、师承稳定与长期民心。',
      cost: '制度建设需要时间；僵化礼制可能压制异议。',
      gameplayTags: ['教育', '信任', '礼制', '师承'],
    ),
    PhilosophyDoctrine(
      school: PhilosophySchool.daoist,
      name: '道家·顺势少扰',
      principle: '尊重事物自身规律，减少无效干预与过度消耗。',
      benefit: '降低治理消耗，提升生态恢复与资源持续性。',
      cost: '面对急迫危机时，消极不作为可能扩大损失。',
      gameplayTags: ['自然', '节制', '生态', '养生'],
    ),
    PhilosophyDoctrine(
      school: PhilosophySchool.moh ist,
      name: '墨家·兼爱非攻',
      principle: '重视互助、节用、实践技术与减少侵害。',
      benefit: '提升协作、工程效率与防御能力。',
      cost: '大规模公共工程需要资源协调，可能与贵族特权冲突。',
      gameplayTags: ['协作', '工造', '守御', '节用'],
    ),
    PhilosophyDoctrine(
      school: PhilosophySchool.legalist,
      name: '法家·明法审势',
      principle: '以公开规则、职责、赏罚和行政能力治理组织。',
      benefit: '提升执行效率、征集能力与制度一致性。',
      cost: '过度依赖惩罚会损害信任，并诱发规避规则。',
      gameplayTags: ['法令', '行政', '考核', '组织'],
    ),
    PhilosophyDoctrine(
      school: PhilosophySchool.yinYang,
      name: '阴阳家·观时察变',
      principle: '观察周期、对待关系与环境变化，安排行动时机。',
      benefit: '提升季节规划、生产排程与事件预判。',
      cost: '若把模型当成绝对预言，容易产生错误确定性。',
      gameplayTags: ['时序', '历法', '环境', '观测'],
    ),
  ];

  static PhilosophyDoctrine? findByName(String name) {
    for (final doctrine in doctrines) {
      if (doctrine.name == name) return doctrine;
    }
    return null;
  }
}
