enum CivilizationRegion { china, mesopotamia, egypt, indus, india }

class CivilizationEra {
  const CivilizationEra({
    required this.id,
    required this.name,
    required this.region,
    required this.periodLabel,
    required this.development,
    required this.pressure,
    required this.knowledgeLegacy,
    required this.confidenceNote,
    this.chinaCentral = false,
  });

  final String id;
  final String name;
  final CivilizationRegion region;
  final String periodLabel;
  final String development;
  final String pressure;
  final String knowledgeLegacy;
  final String confidenceNote;
  final bool chinaCentral;
}

class CivilizationChronicle {
  static const eras = <CivilizationEra>[
    CivilizationEra(
      id: 'china_shang',
      name: '商代',
      region: CivilizationRegion.china,
      periodLabel: '约公元前1600—前1046年（年代框架依研究而异）',
      development: '王权、青铜礼器、祭祀体系与成熟甲骨文字记录相互关联。',
      pressure: '农业生产、王室权力、战争动员和祭祀秩序共同影响国家运行。',
      knowledgeLegacy: '甲骨记录可用于研究王室谱系、战争、天气、收成与文字演变。',
      confidenceNote: '甲骨文是同时代材料；王朝早期年代仍存在不同编年方案。',
      chinaCentral: true,
    ),
    CivilizationEra(
      id: 'china_zhou',
      name: '周代与诸侯秩序',
      region: CivilizationRegion.china,
      periodLabel: '约公元前1046—前256年',
      development: '分封秩序、礼乐传统、诸侯竞争与区域文化发展。',
      pressure: '中央权威变化、兼并战争、土地与人才竞争推动制度调整。',
      knowledgeLegacy: '礼制、诗歌、历史记述和诸子思想成为后世重要知识源流。',
      confidenceNote: '西周、东周及春秋战国的政治阶段需分别处理。',
      chinaCentral: true,
    ),
    CivilizationEra(
      id: 'china_warring',
      name: '春秋战国与百家争鸣',
      region: CivilizationRegion.china,
      periodLabel: '春秋约前770—前476年；战国约前475/403—前221年，分期口径不一',
      development: '诸侯国竞争催生思想辩论、行政改革、军事与技术创新。',
      pressure: '战争、兼并、人口与粮食压力促使各家提出不同治国路径。',
      knowledgeLegacy: '儒、道、墨、法、名、阴阳等传统形成重要思想资源。',
      confidenceNote: '诸子典籍多有编纂层累，不能简单等同于单一作者即时记录。',
      chinaCentral: true,
    ),
    CivilizationEra(
      id: 'china_qin_han',
      name: '秦汉帝国',
      region: CivilizationRegion.china,
      periodLabel: '秦前221—前207年；汉前206/202—公元220年',
      development: '郡县行政、统一制度、交通与文书体系扩展，帝国治理持续调整。',
      pressure: '中央集权、地方治理、财政、边疆与社会秩序之间存在张力。',
      knowledgeLegacy: '经学、史学、律令、天文历法和技术知识得到整理与扩展。',
      confidenceNote: '秦汉制度有继承也有变革，不能概括为一次性完成。',
      chinaCentral: true,
    ),
    CivilizationEra(
      id: 'mesopotamia_urban',
      name: '两河流域早期城邦',
      region: CivilizationRegion.mesopotamia,
      periodLabel: '公元前四千纪后期起，多个城邦阶段',
      development: '城市、灌溉、书写、神庙与宫廷行政发展。',
      pressure: '河流环境、灌溉维护、城邦竞争和贸易网络影响政治经济。',
      knowledgeLegacy: '楔形文字泥板保存行政、法律、数学、天文与文学材料。',
      confidenceNote: '两河流域不是单一民族或连续统一国家。',
    ),
    CivilizationEra(
      id: 'egypt_kingdoms',
      name: '古埃及王国诸时期',
      region: CivilizationRegion.egypt,
      periodLabel: '约公元前3100年起，历经早王朝、古王国、中王国、新王国等阶段',
      development: '尼罗河农业、王权、神庙、书吏体系和大型建筑工程。',
      pressure: '洪水波动、地方权力、继承冲突和外部势力影响王朝兴衰。',
      knowledgeLegacy: '象形文字、行政文书、医学、数学、天文与葬仪文献。',
      confidenceNote: '“古埃及”包含多个王朝与分裂时期，不能视为静止文明。',
    ),
    CivilizationEra(
      id: 'indus_mature',
      name: '印度河成熟城市文明',
      region: CivilizationRegion.indus,
      periodLabel: '约公元前2600—前1900年',
      development: '城市规划、排水系统、标准化度量与远距离交换网络。',
      pressure: '环境变化、河道与季风变动、经济网络调整等因素仍在研究。',
      knowledgeLegacy: '印章、城市遗址与物质文化；文字系统尚未被可靠释读。',
      confidenceNote: '其政治结构、语言和衰退机制存在学术争论，不虚构确定答案。',
    ),
    CivilizationEra(
      id: 'india_vedic',
      name: '古印度吠陀传统',
      region: CivilizationRegion.india,
      periodLabel: '约公元前第二千纪后期至第一千纪前期逐层形成',
      development: '祭仪、口传诗歌、社会组织和思想传统逐步演变。',
      pressure: '聚落、农业、政治组织与祭仪权威之间的关系持续变化。',
      knowledgeLegacy: '吠陀赞歌、祭仪知识以及后续哲学思辨。',
      confidenceNote: '吠陀文本为口传与层累传统，年代范围并非单一确定日期。',
    ),
  ];

  static List<CivilizationEra> get chineseMainline =>
      eras.where((era) => era.chinaCentral).toList(growable: false);

  static List<CivilizationEra> get comparisonCultures =>
      eras.where((era) => !era.chinaCentral).toList(growable: false);
}
