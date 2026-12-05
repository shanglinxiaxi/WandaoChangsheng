enum FactionGrade { wandering, small, established, renowned, great, sacred, supreme }

class ProgressionNames {
  const ProgressionNames({
    this.eraName = '万道纪元',
    this.regionNames = const ['河谷州', '东港', '北林郡', '铁岭郡', '南原郡', '西陉关', '东市郡', '泽湖郡', '中州王畿', '北原草原', '南泽水网', '边疆屯垦'],
    this.realmNames = const ['凡人', '炼气', '筑基', '金丹', '元婴', '化神', '炼虚', '合体', '大乘', '真仙'],
    this.realmStageNames = const ['初期', '中期', '后期', '圆满'],
    this.factionGradeNames = const ['草创', '初立', '立足', '有名', '雄踞', '圣地', '至尊'],
    this.factionRankNames = const ['弟子', '执事', '长老', '副宗主', '宗主'],
  }) : assert(regionNames.length == 12),
       assert(realmNames.length == 10),
       assert(realmStageNames.length == 4),
       assert(factionGradeNames.length == 7),
       assert(factionRankNames.length == 5);
  final String eraName;
  final List<String> regionNames;
  final List<String> realmNames;
  final List<String> realmStageNames;
  final List<String> factionGradeNames;
  final List<String> factionRankNames;
  String regionName(String id) {
    const ids = ['river', 'harbor', 'northwood', 'ironridge', 'southplain', 'westpass', 'eastmarket', 'lakeland', 'capital', 'northgrassland', 'southmarsh', 'frontier'];
    final index = ids.indexOf(id);
    return index < 0 ? id : _at(regionNames, index, '未知地区');
  }
  String realm(int index) => _at(realmNames, index, '未定义境界');
  int realmIndex(String name) {
    final custom = realmNames.indexOf(name);
    if (custom >= 0) return custom;
    const defaults = ProgressionNames();
    final legacy = defaults.realmNames.indexOf(name);
    return legacy >= 0 ? legacy : 0;
  }
  String realmStage(int index) => _at(realmStageNames, index, '未定义阶段');
  String factionGrade(int index) => _at(factionGradeNames, index, '未定义势力等级');
  String factionRank(int index) => _at(factionRankNames, index, '未定义职位');
  Map<String, Object?> toJson() => {
    'eraName': eraName,
    'regionNames': regionNames,
    'realmNames': realmNames,
    'realmStageNames': realmStageNames,
    'factionGradeNames': factionGradeNames,
    'factionRankNames': factionRankNames,
  };

  factory ProgressionNames.fromJson(Map<String, dynamic> json) {
    List<String> read(String key, List<String> fallback) {
      final raw = json[key];
      if (raw is! List) return fallback;
      final values = raw.map((item) => item.toString()).toList();
      return values.length == fallback.length &&
          values.every((item) => item.trim().isNotEmpty)
          ? values : fallback;
    }
    const defaults = ProgressionNames();
    return ProgressionNames(
      eraName: (json['eraName'] as String?)?.trim().isNotEmpty == true
          ? (json['eraName'] as String).trim() : defaults.eraName,
      regionNames: read('regionNames', defaults.regionNames),
      realmNames: read('realmNames', defaults.realmNames),
      realmStageNames: read('realmStageNames', defaults.realmStageNames),
      factionGradeNames: read('factionGradeNames', defaults.factionGradeNames),
      factionRankNames: read('factionRankNames', defaults.factionRankNames),
    );
  }

  ProgressionNames copyWith({String? eraName, List<String>? regionNames, List<String>? realmNames, List<String>? realmStageNames, List<String>? factionGradeNames, List<String>? factionRankNames}) =>
      ProgressionNames(eraName: eraName ?? this.eraName, regionNames: regionNames ?? this.regionNames, realmNames: realmNames ?? this.realmNames, realmStageNames: realmStageNames ?? this.realmStageNames,
        factionGradeNames: factionGradeNames ?? this.factionGradeNames, factionRankNames: factionRankNames ?? this.factionRankNames);
  static String _at(List<String> names, int index, String fallback) =>
      index >= 0 && index < names.length && names[index].trim().isNotEmpty ? names[index] : fallback;
}
