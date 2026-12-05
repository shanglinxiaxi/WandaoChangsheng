enum ArchiveRegion { china, mesopotamia, egypt, indus, india }

class ArchiveBook {
  const ArchiveBook({
    required this.id,
    required this.title,
    required this.region,
    required this.period,
    required this.category,
    required this.summary,
    required this.gameUse,
    required this.sourceNote,
    this.isCore = false,
  });

  final String id;
  final String title;
  final ArchiveRegion region;
  final String period;
  final String category;
  final String summary;
  final String gameUse;
  final String sourceNote;
  final bool isCore;
}

class ArchiveLibrary {
  static const books = <ArchiveBook>[
    ArchiveBook(
      id: 'zhouyi',
      title: '周易',
      region: ArchiveRegion.china,
      period: '西周至战国逐层形成',
      category: '变化、象数与决策',
      summary: '以卦爻和解释传统讨论变化、时位与行动判断；文本层次复杂，不归为单一作者作品。',
      gameUse: '解锁观势、占候与事件分支判断；不能直接把卦象当作必然预言。',
      sourceNote: '依据《易》学史与文本层累研究整理；游戏说明为原创转化。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'shijing',
      title: '诗经',
      region: ArchiveRegion.china,
      period: '西周至春秋诗歌传统',
      category: '诗歌、礼俗与社会生活',
      summary: '保存不同地域和场景的诗歌，可用于观察劳动、婚恋、祭祀与政治表达。',
      gameUse: '开启民情观察、声望叙事与地方风俗线索。',
      sourceNote: '依据先秦诗歌传统概述；不复刻现代译注。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'shangshu',
      title: '尚书',
      region: ArchiveRegion.china,
      period: '先秦文献传统，篇章年代与真伪有争议',
      category: '政令、治理与历史记述',
      summary: '汇集古代政事文献，传世篇章的形成与真伪问题需区别处理。',
      gameUse: '解锁治水、行政、任官与制度建设研究。',
      sourceNote: '采用审慎的文献学表述；不将所有篇章视为同时代实录。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'analects',
      title: '论语',
      region: ArchiveRegion.china,
      period: '春秋末至战国编纂层累',
      category: '仁、礼、义与人格修养',
      summary: '以对话和语录呈现儒家传统中的修身、交往与政治伦理。',
      gameUse: '解锁教化、师徒、信义与角色关系事件。',
      sourceNote: '依据《论语》文本研究；具体章句层次并非都可简单归于孔子本人。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'daodejing',
      title: '道德经',
      region: ArchiveRegion.china,
      period: '战国时期形成与传本演变',
      category: '道、自然与无为',
      summary: '讨论道、德、柔弱、节制和治理，传本存在不同文本形态。',
      gameUse: '解锁顺势修炼、低干预治理与资源节制路线。',
      sourceNote: '依据出土本与传世本研究；游戏机制为原创设计。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'mozi',
      title: '墨子',
      region: ArchiveRegion.china,
      period: '战国时期',
      category: '兼爱、非攻与技术实践',
      summary: '包含伦理、政治论辩及守城、器械等技术传统。',
      gameUse: '解锁工造、防御、协作与减少战争损耗的路线。',
      sourceNote: '依据《墨子》篇章主题整理。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'mengzi',
      title: '孟子',
      region: ArchiveRegion.china,
      period: '战国时期',
      category: '性善、仁政与民本',
      summary: '围绕人性、仁政、义利与政治正当性展开论辩。',
      gameUse: '解锁民心治理、救济与角色道德抉择。',
      sourceNote: '依据《孟子》思想史概述。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'xunzi',
      title: '荀子',
      region: ArchiveRegion.china,
      period: '战国末期',
      category: '礼法、学习与人性论',
      summary: '强调学习、礼义制度与后天塑造，和孟子的人性论形成重要对照。',
      gameUse: '解锁训练制度、组织纪律与长期教育。',
      sourceNote: '依据《荀子》思想史概述。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'hanfeizi',
      title: '韩非子',
      region: ArchiveRegion.china,
      period: '战国末期',
      category: '法、术、势与制度治理',
      summary: '讨论规则、行政技术和权势结构，体现战国竞争环境下的政治现实主义。',
      gameUse: '解锁法令、考核、官僚治理；高压治理可能损害民心。',
      sourceNote: '依据中国法家思想研究。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'sunzi',
      title: '孙子兵法',
      region: ArchiveRegion.china,
      period: '春秋末至战国文本传统',
      category: '战略、情报与止战',
      summary: '强调形势判断、情报、成本控制与以较低代价达成目标。',
      gameUse: '解锁侦察、谈判、补给管理和战前策略。',
      sourceNote: '依据兵学史概述；成书年代存在学术讨论。',
      isCore: true,
    ),
    ArchiveBook(
      id: 'gilgamesh',
      title: '吉尔伽美什史诗',
      region: ArchiveRegion.mesopotamia,
      period: '古代美索不达米亚，多阶段传承',
      category: '英雄、死亡与文明记忆',
      summary: '以王者、友谊、失落和对死亡的追问构成史诗传统。',
      gameUse: '作为远古英雄叙事、有限生命与求取永生主题的比较素材。',
      sourceNote: '依据美索不达米亚文学研究；游戏剧情需原创。',
    ),
    ArchiveBook(
      id: 'egypt_dead',
      title: '亡灵书（现代通称）',
      region: ArchiveRegion.egypt,
      period: '新王国时期及后续传统',
      category: '葬仪、来世与秩序',
      summary: '由多种葬仪咒文组成，版本和篇章组合因时代与墓葬而异。',
      gameUse: '作为灵魂旅程、仪式知识与来世观念的比较素材。',
      sourceNote: '并非单一固定版本的现代意义“书籍”；不复制具体咒文。',
    ),
    ArchiveBook(
      id: 'rigveda',
      title: '梨俱吠陀',
      region: ArchiveRegion.india,
      period: '古印度吠陀传统早期层次',
      category: '赞歌、祭仪与宇宙秩序',
      summary: '以赞歌构成吠陀传统的重要早期文本，反映祭仪与宇宙观。',
      gameUse: '作为声音、仪式、自然力量和秩序观的比较素材。',
      sourceNote: '依据吠陀文献研究；年代为学术估计范围。',
    ),
    ArchiveBook(
      id: 'indus_script',
      title: '印度河文字材料（未释读）',
      region: ArchiveRegion.indus,
      period: '印度河文明时期',
      category: '考古铭文与未解文字',
      summary: '印章等材料保存符号系统，但其语言归属与释读尚无学界共识。',
      gameUse: '作为考古解谜与证据不充分的研究任务，不生成伪造的“译文”。',
      sourceNote: '明确标记未释读；禁止把猜测包装成史实。',
    ),
  ];

  static List<ArchiveBook> forRegion(ArchiveRegion region) =>
      books.where((book) => book.region == region).toList(growable: false);

  static List<ArchiveBook> get chineseCore =>
      books.where((book) => book.isCore).toList(growable: false);
}
