enum FactionGrade { wandering, small, established, renowned, great, sacred, supreme }

class ProgressionNames {
  const ProgressionNames({
    this.realmNames = const ['凡人', '炼气', '筑基', '金丹', '元婴', '化神', '炼虚', '合体', '大乘', '真仙'],
    this.realmStageNames = const ['初期', '中期', '后期', '圆满'],
    this.factionGradeNames = const ['草创', '初立', '立足', '有名', '雄踞', '圣地', '至尊'],
    this.factionRankNames = const ['弟子', '执事', '长老', '副宗主', '宗主'],
  }) : assert(realmNames.length == 10), assert(realmStageNames.length == 4),
       assert(factionGradeNames.length == 7), assert(factionRankNames.length == 5);
  final List<String> realmNames;
  final List<String> realmStageNames;
  final List<String> factionGradeNames;
  final List<String> factionRankNames;
  String realm(int index) => _at(realmNames, index, '未定义境界');
  String realmStage(int index) => _at(realmStageNames, index, '未定义阶段');
  String factionGrade(int index) => _at(factionGradeNames, index, '未定义势力等级');
  String factionRank(int index) => _at(factionRankNames, index, '未定义职位');
  ProgressionNames copyWith({List<String>? realmNames, List<String>? realmStageNames, List<String>? factionGradeNames, List<String>? factionRankNames}) =>
      ProgressionNames(realmNames: realmNames ?? this.realmNames, realmStageNames: realmStageNames ?? this.realmStageNames,
        factionGradeNames: factionGradeNames ?? this.factionGradeNames, factionRankNames: factionRankNames ?? this.factionRankNames);
  static String _at(List<String> names, int index, String fallback) =>
      index >= 0 && index < names.length && names[index].trim().isNotEmpty ? names[index] : fallback;
}
