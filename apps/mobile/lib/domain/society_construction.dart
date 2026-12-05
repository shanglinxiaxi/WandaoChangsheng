import 'society_simulation.dart';

enum SocietyBuildingType {
  granary,
  workshop,
  academy,
  infirmary,
  wall,
  fortress,
  castle,
  city,
}

class SocietyBuilding {
  const SocietyBuilding({
    required this.id,
    required this.regionId,
    required this.type,
    this.level = 1,
    this.condition = 100,
  });

  final String id;
  final String regionId;
  final SocietyBuildingType type;
  final int level;
  final int condition;

  Map<String, Object?> toJson() => {
        'id': id,
        'regionId': regionId,
        'type': type.name,
        'level': level,
        'condition': condition,
      };

  factory SocietyBuilding.fromJson(Map<String, dynamic> json) =>
      SocietyBuilding(
        id: json['id'] as String,
        regionId: json['regionId'] as String,
        type: SocietyBuildingType.values.byName(json['type'] as String),
        level: json['level'] as int? ?? 1,
        condition: json['condition'] as int? ?? 100,
      );
}

class SocietyConstructionProject {
  const SocietyConstructionProject({
    required this.id,
    required this.regionId,
    required this.type,
    this.progress = 0,
    this.delegated = false,
    this.contractorSkills = const <String, int>{},
    this.materialsCommitted = false,
    this.landParcelId,
    this.contractorId,
    this.workerIds = const [],
    this.contractTotal = 0,
    this.contractPaid = 0,
    this.qualityScore = 100,
    this.defaulted = false,
    this.contractStartDay = 0,
    this.contractDueDay = 0,
    this.defaultedDay,
    this.penaltyAmount = 0,
    this.rectificationAttempts = 0,
    this.rectificationRequired = false,
    this.qualityAccepted = false,
  });

  final String id;
  final String regionId;
  final SocietyBuildingType type;
  final int progress;
  final bool delegated;
  final Map<String, int> contractorSkills;
  final bool materialsCommitted;
  final String? landParcelId;
  final String? contractorId;
  final List<String> workerIds;
  final int contractTotal;
  final int contractPaid;
  final int qualityScore;
  final bool defaulted;
  final int contractStartDay;
  final int contractDueDay;
  final int? defaultedDay;
  final int penaltyAmount;
  final int rectificationAttempts;
  final bool rectificationRequired;
  final bool qualityAccepted;

  SocietyConstructionProject copyWith({
    int? progress,
    bool? materialsCommitted,
    String? landParcelId,
    String? contractorId,
    List<String>? workerIds,
    int? contractPaid,
    int? qualityScore,
    bool? defaulted,
    int? contractStartDay,
    int? contractDueDay,
    int? defaultedDay,
    int? penaltyAmount,
    int? rectificationAttempts,
    bool? rectificationRequired,
    bool? qualityAccepted,
  }) =>
      SocietyConstructionProject(
        id: id,
        regionId: regionId,
        type: type,
        progress: progress ?? this.progress,
        delegated: delegated,
        contractorSkills: contractorSkills,
        materialsCommitted: materialsCommitted ?? this.materialsCommitted,
        landParcelId: landParcelId ?? this.landParcelId,
        contractorId: contractorId ?? this.contractorId,
        workerIds: workerIds ?? this.workerIds,
        contractTotal: contractTotal,
        contractPaid: contractPaid ?? this.contractPaid,
        qualityScore: qualityScore ?? this.qualityScore,
        defaulted: defaulted ?? this.defaulted,
        contractStartDay: contractStartDay ?? this.contractStartDay,
        contractDueDay: contractDueDay ?? this.contractDueDay,
        defaultedDay: defaultedDay ?? this.defaultedDay,
        penaltyAmount: penaltyAmount ?? this.penaltyAmount,
        rectificationAttempts: rectificationAttempts ?? this.rectificationAttempts,
        rectificationRequired: rectificationRequired ?? this.rectificationRequired,
        qualityAccepted: qualityAccepted ?? this.qualityAccepted,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'regionId': regionId,
        'type': type.name,
        'progress': progress,
        'delegated': delegated,
        'contractorSkills': contractorSkills,
        'materialsCommitted': materialsCommitted,
        'landParcelId': landParcelId,
        'contractorId': contractorId,
        'workerIds': workerIds,
        'contractTotal': contractTotal,
        'contractPaid': contractPaid,
        'qualityScore': qualityScore,
        'defaulted': defaulted,
        'contractStartDay': contractStartDay,
        'contractDueDay': contractDueDay,
        'defaultedDay': defaultedDay,
        'penaltyAmount': penaltyAmount,
        'rectificationAttempts': rectificationAttempts,
        'rectificationRequired': rectificationRequired,
        'qualityAccepted': qualityAccepted,
      };

  factory SocietyConstructionProject.fromJson(Map<String, dynamic> json) =>
      SocietyConstructionProject(
        id: json['id'] as String,
        regionId: json['regionId'] as String,
        type: SocietyBuildingType.values.byName(json['type'] as String),
        progress: json['progress'] as int? ?? 0,
        delegated: json['delegated'] as bool? ?? false,
        contractorSkills: Map<String, int>.from(
          json['contractorSkills'] as Map? ?? const <String, int>{},
        ),
        materialsCommitted: json['materialsCommitted'] as bool? ?? false,
        landParcelId: json['landParcelId'] as String?,
        contractorId: json['contractorId'] as String?,
        workerIds: (json['workerIds'] as List? ?? const []).cast<String>(),
        contractTotal: json['contractTotal'] as int? ?? 0,
        contractPaid: json['contractPaid'] as int? ?? 0,
        qualityScore: json['qualityScore'] as int? ?? 100,
        defaulted: json['defaulted'] as bool? ?? false,
        contractStartDay: json['contractStartDay'] as int? ?? 0,
        contractDueDay: json['contractDueDay'] as int? ?? 0,
        defaultedDay: json['defaultedDay'] as int?,
        penaltyAmount: json['penaltyAmount'] as int? ?? 0,
        rectificationAttempts: json['rectificationAttempts'] as int? ?? 0,
        rectificationRequired: json['rectificationRequired'] as bool? ?? false,
        qualityAccepted: json['qualityAccepted'] as bool? ?? false,
      );
}

class SocietyConstructionContext {
  const SocietyConstructionContext({
    required this.regionId,
    required this.population,
    required this.availableLabor,
    required this.treasury,
    required this.materials,
    required this.skills,
    required this.buildings,
    this.order = 60,
    this.hasLandRight = true,
    this.officialAuthorization = false,
  });

  final String regionId;
  final int population;
  final int availableLabor;
  final int treasury;
  final Map<String, int> materials;
  final Map<SocietySkill, int> skills;
  final List<SocietyBuilding> buildings;
  final int order;
  final bool hasLandRight;
  final bool officialAuthorization;
}

class SocietyConstructionQuote {
  const SocietyConstructionQuote({
    required this.type,
    required this.materialCost,
    required this.treasuryCost,
    required this.minimumLabor,
    required this.minimumLandArea,
    required this.minimumSkills,
    required this.prerequisites,
  });

  final SocietyBuildingType type;
  final Map<String, int> materialCost;
  final int treasuryCost;
  final int minimumLabor;
  final int minimumLandArea;
  final Map<SocietySkill, int> minimumSkills;
  final Set<SocietyBuildingType> prerequisites;
}

class SocietyConstructionResult {
  const SocietyConstructionResult({
    required this.project,
    required this.materialsAfter,
    required this.treasuryAfter,
    required this.message,
  });

  final SocietyConstructionProject project;
  final Map<String, int> materialsAfter;
  final int treasuryAfter;
  final String message;
}

class SocietyConstructionUpgradeResult {
  const SocietyConstructionUpgradeResult({
    required this.building,
    required this.materialsAfter,
    required this.treasuryAfter,
  });

  final SocietyBuilding building;
  final Map<String, int> materialsAfter;
  final int treasuryAfter;
}

class SocietyConstructionRepairResult {
  const SocietyConstructionRepairResult({
    required this.building,
    required this.materialsAfter,
    required this.treasuryAfter,
  });

  final SocietyBuilding building;
  final Map<String, int> materialsAfter;
  final int treasuryAfter;
}

class SocietyConstructionEngine {
  const SocietyConstructionEngine();

  SocietyConstructionQuote quote(SocietyBuildingType type) {
    switch (type) {
      case SocietyBuildingType.granary:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'timber': 20, 'stone': 10},
          treasuryCost: 10,
          minimumLabor: 3,
          minimumLandArea: 2,
          minimumSkills: {SocietySkill.construction: 3},
          prerequisites: {},
        );
      case SocietyBuildingType.workshop:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'timber': 30, 'stone': 15, 'iron': 5},
          treasuryCost: 20,
          minimumLabor: 4,
          minimumLandArea: 3,
          minimumSkills: {SocietySkill.construction: 4, SocietySkill.craftsmanship: 2},
          prerequisites: {SocietyBuildingType.granary},
        );
      case SocietyBuildingType.academy:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'timber': 40, 'stone': 30},
          treasuryCost: 40,
          minimumLabor: 5,
          minimumLandArea: 4,
          minimumSkills: {SocietySkill.construction: 5, SocietySkill.governance: 2},
          prerequisites: {SocietyBuildingType.workshop},
        );
      case SocietyBuildingType.infirmary:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'timber': 25, 'stone': 25, 'herbs': 10},
          treasuryCost: 35,
          minimumLabor: 4,
          minimumLandArea: 3,
          minimumSkills: {SocietySkill.construction: 3, SocietySkill.medicine: 5, SocietySkill.publicHealth: 2},
          prerequisites: {SocietyBuildingType.academy},
        );
      case SocietyBuildingType.wall:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'stone': 60, 'timber': 15, 'iron': 5},
          treasuryCost: 45,
          minimumLabor: 8,
          minimumLandArea: 5,
          minimumSkills: {SocietySkill.construction: 8, SocietySkill.engineering: 3},
          prerequisites: {SocietyBuildingType.workshop},
        );
      case SocietyBuildingType.fortress:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'stone': 100, 'timber': 40, 'iron': 20},
          treasuryCost: 100,
          minimumLabor: 15,
          minimumLandArea: 12,
          minimumSkills: {
            SocietySkill.construction: 10,
            SocietySkill.fortification: 8,
            SocietySkill.engineering: 5,
          },
          prerequisites: {SocietyBuildingType.wall, SocietyBuildingType.academy},
        );
      case SocietyBuildingType.castle:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'stone': 180, 'timber': 100, 'iron': 50},
          treasuryCost: 250,
          minimumLabor: 30,
          minimumLandArea: 20,
          minimumSkills: {
            SocietySkill.construction: 15,
            SocietySkill.fortification: 12,
            SocietySkill.engineering: 10,
            SocietySkill.governance: 8,
          },
          prerequisites: {SocietyBuildingType.fortress, SocietyBuildingType.academy},
        );
      case SocietyBuildingType.city:
        return SocietyConstructionQuote(
          type: type,
          materialCost: {'stone': 300, 'timber': 200, 'iron': 100},
          treasuryCost: 600,
          minimumLabor: 60,
          minimumLandArea: 30,
          minimumSkills: {
            SocietySkill.construction: 20,
            SocietySkill.fortification: 15,
            SocietySkill.engineering: 15,
            SocietySkill.governance: 15,
          },
          prerequisites: {
            SocietyBuildingType.fortress,
            SocietyBuildingType.castle,
            SocietyBuildingType.academy,
          },
        );
    }
  }

  SocietyConstructionResult start({
    required String projectId,
    required SocietyBuildingType type,
    required SocietyConstructionContext context,
    required bool delegated,
    Map<SocietySkill, int> contractorSkills = const {},
  }) {
    if (projectId.trim().isEmpty) throw ArgumentError('建设项目编号不能为空');
    final blueprint = quote(type);
    final completed = context.buildings
        .where((building) => building.regionId == context.regionId)
        .map((building) => building.type)
        .toSet();
    final missing = blueprint.prerequisites.difference(completed);
    if (missing.isNotEmpty) {
      throw StateError('缺少前置建筑：${missing.map((item) => item.name).join(',')}');
    }
    if (!context.hasLandRight) throw StateError('没有合法土地使用权，不能开工');
    if (type == SocietyBuildingType.fortress &&
        (context.population < 20 || context.order < 40)) {
      throw StateError('堡垒建设需要至少20人口且地区秩序不低于40');
    }
    if (type == SocietyBuildingType.castle &&
        (context.population < 50 || context.order < 60)) {
      throw StateError('城堡建设需要至少50人口且地区秩序不低于60');
    }
    if (type == SocietyBuildingType.city &&
        (context.population < 100 || context.order < 70)) {
      throw StateError('城池建设需要至少100人口且地区秩序不低于70');
    }

    if (delegated) {
      if (!context.officialAuthorization) {
        throw StateError('委托建设需要治理权限或正式授权');
      }
      for (final requirement in blueprint.minimumSkills.entries) {
        if ((contractorSkills[requirement.key] ?? 0) < requirement.value) {
          throw StateError('承包方技能不足：${requirement.key.name}');
        }
      }
      final contract = blueprint.treasuryCost * 2;
      final deposit = (contract * 30 + 99) ~/ 100;
      if (context.treasury < deposit) throw StateError('财政不足，无法支付委托工程首期款');
      return SocietyConstructionResult(
        project: SocietyConstructionProject(
          id: projectId,
          regionId: context.regionId,
          type: type,
          delegated: true,
          contractorSkills: Map.unmodifiable({
            for (final entry in contractorSkills.entries) entry.key.name: entry.value,
          }),
          contractTotal: contract,
          contractPaid: deposit,
        ),
        materialsAfter: Map.unmodifiable(context.materials),
        treasuryAfter: context.treasury - deposit,
        message: '委托合同已签订：支付30%预付款，其余按工程节点付款，竣工后质量验收结算',
      );
    }

    if (context.availableLabor < blueprint.minimumLabor) {
      throw StateError('可用劳动力不足：至少需要${blueprint.minimumLabor}人');
    }
    for (final requirement in blueprint.minimumSkills.entries) {
      if ((context.skills[requirement.key] ?? 0) < requirement.value) {
        throw StateError('营造前置技能不足：${requirement.key.name}至少${requirement.value}级');
      }
    }
    if (context.treasury < blueprint.treasuryCost) throw StateError('财政不足，无法支付工程费用');
    for (final requirement in blueprint.materialCost.entries) {
      if ((context.materials[requirement.key] ?? 0) < requirement.value) {
        throw StateError('建筑材料不足：${requirement.key}');
      }
    }
    final remaining = Map<String, int>.from(context.materials);
    for (final requirement in blueprint.materialCost.entries) {
      remaining[requirement.key] = remaining[requirement.key]! - requirement.value;
    }
    return SocietyConstructionResult(
      project: SocietyConstructionProject(
        id: projectId,
        regionId: context.regionId,
        type: type,
        materialsCommitted: true,
      ),
      materialsAfter: Map.unmodifiable(remaining),
      treasuryAfter: context.treasury - blueprint.treasuryCost,
      message: '自建工程已立项，材料与财政已锁定；后续按工期推进并验收',
    );
  }

  SocietyConstructionProject advance(
    SocietyConstructionProject project, {
    required int availableLabor,
    required Map<SocietySkill, int> workerSkills,
  }) {
    final blueprint = quote(project.type);
    if (availableLabor < blueprint.minimumLabor) {
      throw StateError('施工劳动力不足，工程停工');
    }
    var skill = 0;
    for (final requirement in blueprint.minimumSkills.entries) {
      final actual = project.delegated
          ? (project.contractorSkills[requirement.key.name] ?? 0)
          : (workerSkills[requirement.key] ?? 0);
      if (actual < requirement.value) {
        throw StateError('施工技能不足：${requirement.key.name}');
      }
      skill += actual;
    }
    final laborFactor = (availableLabor ~/ blueprint.minimumLabor).clamp(1, 3).toInt();
    final progress = project.progress + (10 + skill ~/ 3) * laborFactor;
    return project.copyWith(progress: progress.clamp(0, 100).toInt());
  }

  SocietyBuilding commission(
    SocietyConstructionProject project, {
    required Map<SocietySkill, int> inspectorSkills,
  }) {
    if (project.progress < 100) throw StateError('工程尚未达到竣工进度，不能验收');
    if ((inspectorSkills[SocietySkill.engineering] ?? 0) < 3 ||
        (inspectorSkills[SocietySkill.governance] ?? 0) < 2) {
      throw StateError('竣工验收需要工程与治理知识');
    }
    return SocietyBuilding(
      id: project.id,
      regionId: project.regionId,
      type: project.type,
      condition: 100,
    );
  }

  SocietyConstructionUpgradeResult upgrade(
    SocietyBuilding building, {
    required int availableLabor,
    required int constructionSkill,
    required int treasury,
    required Map<String, int> materials,
  }) {
    final blueprint = quote(building.type);
    final skillRequired = 3 + building.level * 2;
    if (availableLabor < blueprint.minimumLabor) {
      throw StateError('升级劳动力不足');
    }
    if (constructionSkill < skillRequired) {
      throw StateError('升级需要营造技能至少$skillRequired级');
    }
    final treasuryCost = blueprint.treasuryCost * building.level;
    if (treasury < treasuryCost) throw StateError('升级财政不足');
    final nextMaterials = Map<String, int>.from(materials);
    for (final entry in blueprint.materialCost.entries) {
      final required = entry.value * building.level;
      if ((nextMaterials[entry.key] ?? 0) < required) {
        throw StateError('升级材料不足：${entry.key}');
      }
      nextMaterials[entry.key] = nextMaterials[entry.key]! - required;
    }
    final upgraded = SocietyBuilding(
      id: building.id,
      regionId: building.regionId,
      type: building.type,
      level: building.level + 1,
      condition: building.condition,
    );
    return SocietyConstructionUpgradeResult(
      building: upgraded,
      materialsAfter: Map.unmodifiable(nextMaterials),
      treasuryAfter: treasury - treasuryCost,
    );
  }

  bool shouldMaintain(SocietyBuilding building) => building.condition < 60;

  SocietyConstructionRepairResult repair(
    SocietyBuilding building, {
    required int repairSkill,
    required Map<String, int> materials,
    required int treasury,
  }) {
    if (repairSkill < 3) throw StateError('修缮需要至少3级营造技能');
    if (building.condition >= 100) throw StateError('建筑状态良好，无需修缮');
    if ((materials['timber'] ?? 0) < 5 ||
        (materials['stone'] ?? 0) < 5 ||
        treasury < 5) {
      throw StateError('修缮材料或财政不足');
    }
    final materialsAfter = Map<String, int>.from(materials)
      ..['timber'] = materials['timber']! - 5
      ..['stone'] = materials['stone']! - 5;
    return SocietyConstructionRepairResult(
      building: SocietyBuilding(
        id: building.id,
        regionId: building.regionId,
        type: building.type,
        level: building.level,
        condition: (building.condition + 30).clamp(0, 100).toInt(),
      ),
      materialsAfter: Map.unmodifiable(materialsAfter),
      treasuryAfter: treasury - 5,
    );
  }

  List<SocietyBuildingType> suggest({
    required int population,
    required int warehouseCapacity,
    required int dailyFoodDemand,
    required int order,
    required Set<SocietyBuildingType> existing,
  }) {
    final suggestions = <SocietyBuildingType>[];
    if (!existing.contains(SocietyBuildingType.granary) &&
        warehouseCapacity < dailyFoodDemand * 30) {
      suggestions.add(SocietyBuildingType.granary);
    }
    if (population >= 10 && !existing.contains(SocietyBuildingType.academy)) {
      suggestions.add(SocietyBuildingType.academy);
    }
    if (population >= 20 && order < 55 &&
        !existing.contains(SocietyBuildingType.wall)) {
      suggestions.add(SocietyBuildingType.wall);
    }
    if (population >= 20 && order >= 40 &&
        !existing.contains(SocietyBuildingType.fortress)) {
      suggestions.add(SocietyBuildingType.fortress);
    }
    if (population >= 50 && order >= 60 &&
        !existing.contains(SocietyBuildingType.castle)) {
      suggestions.add(SocietyBuildingType.castle);
    }
    if (population >= 100 && order >= 70 &&
        existing.contains(SocietyBuildingType.fortress) &&
        existing.contains(SocietyBuildingType.castle) &&
        !existing.contains(SocietyBuildingType.city)) {
      suggestions.add(SocietyBuildingType.city);
    }
    return suggestions;
  }
}
