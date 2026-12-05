import 'society_construction.dart';
import 'society_simulation.dart';
import 'world_map.dart';
import 'world_economy.dart';

enum WorldLandUse {
  farmland,
  residential,
  market,
  industry,
  education,
  healthcare,
  defense,
  constructionSite,
  wilderness,
}

enum WorldLandTitle { private, communal, crown }

enum WorldIntentType {
  startConstruction,
  advanceConstruction,
  commissionConstruction,
  rectifyConstruction,
  repairBuilding,
  upgradeBuilding,
  transferLand,
  changeLandUse,
  scheduleSocietyTask,
  allocatePersonSkills,
  manageEconomy,
}

class WorldLandParcel {
  const WorldLandParcel({
    required this.id,
    required this.regionId,
    required this.area,
    required this.quality,
    required this.ownerId,
    this.use = WorldLandUse.farmland,
    this.title = WorldLandTitle.private,
    this.irrigation = 0,
    this.reservedByProjectId,
  });

  final String id;
  final String regionId;
  final int area;
  final int quality;
  final String ownerId;
  final WorldLandUse use;
  final WorldLandTitle title;
  final int irrigation;
  final String? reservedByProjectId;

  WorldLandParcel copyWith({
    String? ownerId,
    WorldLandUse? use,
    int? irrigation,
    String? reservedByProjectId,
    bool clearReservation = false,
  }) => WorldLandParcel(
    id: id,
    regionId: regionId,
    area: area,
    quality: quality,
    ownerId: ownerId ?? this.ownerId,
    use: use ?? this.use,
    title: title,
    irrigation: irrigation ?? this.irrigation,
    reservedByProjectId: clearReservation ? null : (reservedByProjectId ?? this.reservedByProjectId),
  );

  Map<String, Object?> toJson() => {
    'id': id, 'regionId': regionId, 'area': area, 'quality': quality,
    'ownerId': ownerId, 'use': use.name, 'title': title.name,
    'irrigation': irrigation, 'reservedByProjectId': reservedByProjectId,
  };

  factory WorldLandParcel.fromJson(Map<String, dynamic> json) => WorldLandParcel(
    id: json['id'] as String,
    regionId: json['regionId'] as String,
    area: json['area'] as int,
    quality: json['quality'] as int,
    ownerId: json['ownerId'] as String,
    use: WorldLandUse.values.byName(json['use'] as String? ?? 'farmland'),
    title: WorldLandTitle.values.byName(json['title'] as String? ?? 'private'),
    irrigation: json['irrigation'] as int? ?? 0,
    reservedByProjectId: json['reservedByProjectId'] as String?,
  );
}

class WorldResourceStock {
  const WorldResourceStock({
    required this.regionId,
    this.items = const <String, int>{},
  });

  final String regionId;
  final Map<String, int> items;

  WorldResourceStock copyWith({Map<String, int>? items}) =>
      WorldResourceStock(regionId: regionId, items: items ?? this.items);

  Map<String, Object?> toJson() => {'regionId': regionId, 'items': items};

  factory WorldResourceStock.fromJson(Map<String, dynamic> json) =>
      WorldResourceStock(
        regionId: json['regionId'] as String,
        items: Map<String, int>.from(json['items'] as Map? ?? const {}),
      );
}

class WorldHealthRecord {
  const WorldHealthRecord({
    required this.householdId,
    this.diseaseBurden = 10,
    this.sanitation = 50,
    this.nutrition = 60,
    this.lastOutbreakDay = 0,
  });

  final String householdId;
  final int diseaseBurden;
  final int sanitation;
  final int nutrition;
  final int lastOutbreakDay;

  WorldHealthRecord copyWith({
    int? diseaseBurden,
    int? sanitation,
    int? nutrition,
    int? lastOutbreakDay,
  }) => WorldHealthRecord(
    householdId: householdId,
    diseaseBurden: diseaseBurden ?? this.diseaseBurden,
    sanitation: sanitation ?? this.sanitation,
    nutrition: nutrition ?? this.nutrition,
    lastOutbreakDay: lastOutbreakDay ?? this.lastOutbreakDay,
  );

  Map<String, Object?> toJson() => {
    'householdId': householdId, 'diseaseBurden': diseaseBurden,
    'sanitation': sanitation, 'nutrition': nutrition,
    'lastOutbreakDay': lastOutbreakDay,
  };

  factory WorldHealthRecord.fromJson(Map<String, dynamic> json) =>
      WorldHealthRecord(
        householdId: json['householdId'] as String,
        diseaseBurden: json['diseaseBurden'] as int? ?? 10,
        sanitation: json['sanitation'] as int? ?? 50,
        nutrition: json['nutrition'] as int? ?? 60,
        lastOutbreakDay: json['lastOutbreakDay'] as int? ?? 0,
      );
}

class WorldContractor {
  const WorldContractor({
    required this.id,
    required this.regionId,
    required this.name,
    required this.skills,
    required this.availableLabor,
    this.reputation = 50,
    this.active = true,
  });

  final String id;
  final String regionId;
  final String name;
  final Map<String, int> skills;
  final int availableLabor;
  final int reputation;
  final bool active;

  WorldContractor copyWith({int? reputation, bool? active}) => WorldContractor(
    id: id, regionId: regionId, name: name, skills: skills,
    availableLabor: availableLabor,
    reputation: (reputation ?? this.reputation).clamp(0, 100).toInt(),
    active: active ?? this.active,
  );

  Map<String, Object?> toJson() => {
    'id': id, 'regionId': regionId, 'name': name, 'skills': skills,
    'availableLabor': availableLabor, 'reputation': reputation, 'active': active,
  };

  factory WorldContractor.fromJson(Map<String, dynamic> json) =>
      WorldContractor(
        id: json['id'] as String,
        regionId: json['regionId'] as String,
        name: json['name'] as String,
        skills: Map<String, int>.from(json['skills'] as Map? ?? const {}),
        availableLabor: json['availableLabor'] as int? ?? 0,
        reputation: json['reputation'] as int? ?? 50,
        active: json['active'] as bool? ?? true,
      );
}

class WorldEventRecord {
  const WorldEventRecord({
    required this.id,
    required this.day,
    required this.type,
    required this.summary,
    this.subjectId,
  });

  final String id;
  final int day;
  final String type;
  final String summary;
  final String? subjectId;

  Map<String, Object?> toJson() => {
    'id': id, 'day': day, 'type': type, 'summary': summary, 'subjectId': subjectId,
  };

  factory WorldEventRecord.fromJson(Map<String, dynamic> json) =>
      WorldEventRecord(
        id: json['id'] as String,
        day: json['day'] as int,
        type: json['type'] as String,
        summary: json['summary'] as String,
        subjectId: json['subjectId'] as String?,
      );
}

class IntegratedWorldState {
  const IntegratedWorldState({
    required this.society,
    this.land = const [],
    this.buildings = const [],
    this.projects = const [],
    this.stocks = const [],
    this.health = const [],
    this.contractors = const [],
    this.events = const [],
    this.schemaVersion = 3,
    this.map = const WorldMapState(),
    this.economy = const WorldEconomyState(),
  });

  final SocietyWorldState society;
  final List<WorldLandParcel> land;
  final List<SocietyBuilding> buildings;
  final List<SocietyConstructionProject> projects;
  final List<WorldResourceStock> stocks;
  final List<WorldHealthRecord> health;
  final List<WorldContractor> contractors;
  final List<WorldEventRecord> events;
  final int schemaVersion;
  final WorldMapState map;
  final WorldEconomyState economy;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'map': map.toJson(),
    'economy': economy.toJson(),
    'society': society.toJson(),
    'land': land.map((item) => item.toJson()).toList(),
    'buildings': buildings.map((item) => item.toJson()).toList(),
    'projects': projects.map((item) => item.toJson()).toList(),
    'stocks': stocks.map((item) => item.toJson()).toList(),
    'health': health.map((item) => item.toJson()).toList(),
    'contractors': contractors.map((item) => item.toJson()).toList(),
    'events': events.map((item) => item.toJson()).toList(),
  };

  factory IntegratedWorldState.fromJson(Map<String, dynamic> json) =>
      IntegratedWorldState(
        schemaVersion: json['schemaVersion'] as int? ?? 1,
        map: json['map'] is Map<String, dynamic>
            ? WorldMapState.fromJson(json['map'] as Map<String, dynamic>)
            : const WorldMapState(),
        economy: json['economy'] is Map<String, dynamic>
            ? WorldEconomyState.fromJson(json['economy'] as Map<String, dynamic>)
            : const WorldEconomyState(),
        society: SocietyWorldState.fromJson(
          json['society'] as Map<String, dynamic>? ?? const <String, dynamic>{},
        ),
        land: (json['land'] as List? ?? const [])
            .map((item) => WorldLandParcel.fromJson(item as Map<String, dynamic>))
            .toList(),
        buildings: (json['buildings'] as List? ?? const [])
            .map((item) => SocietyBuilding.fromJson(item as Map<String, dynamic>))
            .toList(),
        projects: (json['projects'] as List? ?? const [])
            .map((item) => SocietyConstructionProject.fromJson(item as Map<String, dynamic>))
            .toList(),
        stocks: (json['stocks'] as List? ?? const [])
            .map((item) => WorldResourceStock.fromJson(item as Map<String, dynamic>))
            .toList(),
        health: (json['health'] as List? ?? const [])
            .map((item) => WorldHealthRecord.fromJson(item as Map<String, dynamic>))
            .toList(),
        contractors: (json['contractors'] as List? ?? const [])
            .map((item) => WorldContractor.fromJson(item as Map<String, dynamic>))
            .toList(),
        events: (json['events'] as List? ?? const [])
            .map((item) => WorldEventRecord.fromJson(item as Map<String, dynamic>))
            .toList(),
      );
}

class WorldIntent {
  const WorldIntent({
    required this.id,
    required this.type,
    required this.regionId,
    this.requesterId = 'player',
    this.actorIds = const [],
    this.projectId,
    this.buildingId,
    this.parcelId,
    this.buildingType,
    this.targetOwnerId,
    this.landUse,
    this.delegated = false,
    this.contractorId,
    this.authorized = false,
    this.amount = 1,
    this.personId,
    this.skillAllocation,
    this.societyTask,
    this.economyIntent,
  });

  final String id;
  final WorldIntentType type;
  final String regionId;
  final String requesterId;
  final List<String> actorIds;
  final String? projectId;
  final String? buildingId;
  final String? parcelId;
  final SocietyBuildingType? buildingType;
  final String? targetOwnerId;
  final WorldLandUse? landUse;
  final bool delegated;
  final String? contractorId;
  final bool authorized;
  final int amount;
  final String? personId;
  final Map<String, int>? skillAllocation;
  final SocietyTask? societyTask;
  final WorldEconomyIntent? economyIntent;
}

class WorldPlanProposal {
  const WorldPlanProposal({
    required this.id,
    required this.intent,
    required this.rationale,
    required this.requiresApproval,
  });

  final String id;
  final WorldIntent intent;
  final String rationale;
  final bool requiresApproval;
}

class WorldLaborSnapshot {
  const WorldLaborSnapshot({
    required this.regionId,
    required this.totalAdults,
    required this.availableLabor,
    required this.buildingDemand,
    required this.diseaseLoss,
  });

  final String regionId;
  final int totalAdults;
  final int availableLabor;
  final int buildingDemand;
  final int diseaseLoss;
}

class WorldTransactionResult {
  const WorldTransactionResult({
    required this.state,
    required this.summaries,
  });

  final IntegratedWorldState state;
  final List<String> summaries;
}

class WorldTransactionEngine {
  const WorldTransactionEngine();

  static const _construction = SocietyConstructionEngine();

  SocietySkill? _skillByName(String name) {
    for (final skill in SocietySkill.values) {
      if (skill.name == name) return skill;
    }
    return null;
  }

  Map<SocietySkill, int> _skillTotals(
    List<SocietyPerson> people,
    List<String> actorIds,
  ) {
    final totals = <SocietySkill, int>{};
    if (actorIds.toSet().length != actorIds.length) {
      throw StateError('同一人员不能在一项意图中重复计数');
    }
    for (final id in actorIds) {
      final person = people.where((item) => item.id == id).firstOrNull;
      if (person == null || !person.active) throw StateError('建设参与者不可用：$id');
      for (final skill in SocietySkill.values) {
        totals[skill] = (totals[skill] ?? 0) + person.skillRank(skill);
      }
    }
    return totals;
  }

  void _validate(IntegratedWorldState state) {
    const SocietyTaskGraph().validate(state.society);
    const WorldEconomyEngine().validate(state.economy);
    for (final region in state.society.regions) {
      final fiscalEntries = state.economy.fiscalEntries
          .where((entry) => entry.regionId == region.id).toList();
      if (fiscalEntries.isNotEmpty && fiscalEntries.last.balanceAfter != region.treasury) {
        throw StateError('地区财政流水与当前余额不一致：${region.id}');
      }
    }
    final ids = <String>{};
    for (final parcel in state.land) {
      if (!ids.add(parcel.id)) throw StateError('地块编号重复：${parcel.id}');
      if (parcel.area <= 0 || parcel.quality < 0 || parcel.quality > 100 ||
          parcel.irrigation < 0 || parcel.irrigation > 100) {
        throw StateError('地块参数越界：${parcel.id}');
      }
    }
    ids.clear();
    for (final building in state.buildings) {
      if (!ids.add(building.id)) throw StateError('建筑编号重复：${building.id}');
      if (building.level <= 0 || building.condition < 0 || building.condition > 100) {
        throw StateError('建筑状态越界：${building.id}');
      }
    }
    ids.clear();
    for (final project in state.projects) {
      if (!ids.add(project.id)) throw StateError('建设项目编号重复：${project.id}');
      if (project.progress < 0 || project.progress > 100) {
        throw StateError('建设进度越界：${project.id}');
      }
    }
    final peopleIds = <String>{};
    for (final person in state.society.people) {
      if (person.id.trim().isEmpty || !peopleIds.add(person.id)) {
        throw StateError('人物编号为空或重复：${person.id}');
      }
    }
    final householdIds = <String>{};
    for (final home in state.society.households) {
      if (home.id.trim().isEmpty || !householdIds.add(home.id)) {
        throw StateError('家庭编号为空或重复：${home.id}');
      }
    }
    final regionIds = <String>{};
    for (final region in state.society.regions) {
      if (region.id.trim().isEmpty || !regionIds.add(region.id)) {
        throw StateError('地区编号为空或重复：${region.id}');
      }
    }
    for (final region in state.society.regions) {
      if (region.storageProtection < 0 || region.storageProtection > 100 ||
          region.constructionDemand < 0) {
        throw StateError('地区建筑经济参数越界：${region.id}');
      }
    }
    if (state.map.width <= 0 || state.map.height <= 0) {
      throw StateError('世界地图尺寸无效');
    }
    if (state.map.nodes.isEmpty && state.map.routes.isNotEmpty) {
      throw StateError('地图道路不能脱离地图节点存在');
    }
    if (state.map.nodes.isNotEmpty) {
      final mapRegionIds = <String>{};
      final nodeIds = <String>{};
      for (final node in state.map.nodes) {
        if (!nodeIds.add(node.id) || !mapRegionIds.add(node.regionId) ||
            !regionIds.contains(node.regionId) ||
            node.x < 0 || node.x > state.map.width ||
            node.y < 0 || node.y > state.map.height ||
            node.elevation < 0 || node.strategicValue < 0 || node.strategicValue > 100) {
          throw StateError('地图节点无效或地区重复：${node.id}');
        }
      }
      if (state.map.nodes.isNotEmpty &&
          (mapRegionIds.length != regionIds.length ||
              !mapRegionIds.containsAll(regionIds))) {
        throw StateError('世界地图必须为每个已登记地区提供且仅提供一个节点');
      }
      final routeIds = <String>{};
      for (final route in state.map.routes) {
        if (!routeIds.add(route.id) ||
            route.fromRegionId == route.toRegionId ||
            !mapRegionIds.contains(route.fromRegionId) ||
            !mapRegionIds.contains(route.toRegionId) ||
            route.distance <= 0 || route.roadLevel < 0 || route.roadLevel > 3 ||
            route.danger < 0 || route.danger > 100 || route.toll < 0) {
          throw StateError('地图道路数据无效或重复：${route.id}');
        }
      }
    }
    for (final task in state.society.tasks) {
      if (task.routeCost < 0 || task.routeToll < 0 || task.travelDays < 0 ||
          task.routeDanger < 0 || task.routeDanger > 100) {
        throw StateError('任务路线参数无效：${task.id}');
      }
    }
    if (state.society.regions.isNotEmpty) {
      for (final person in state.society.people) {
        if (!regionIds.contains(person.regionId)) {
          throw StateError('人物所在地区不存在：${person.id}');
        }
      }
      for (final home in state.society.households) {
        if (!regionIds.contains(home.regionId)) {
          throw StateError('家庭所在地区不存在：${home.id}');
        }
      }
    }
    final parcelIds = <String>{};
    for (final parcel in state.land) {
      if (parcel.id.trim().isEmpty || !parcelIds.add(parcel.id) ||
          !regionIds.contains(parcel.regionId) || parcel.ownerId.trim().isEmpty ||
          parcel.area <= 0 || parcel.quality < 0 || parcel.quality > 100 ||
          parcel.irrigation < 0 || parcel.irrigation > 100) {
        throw StateError('地块编号、权属、面积、地力或灌溉参数无效：${parcel.id}');
      }
    }
    for (final parcel in state.land.where((item) => item.reservedByProjectId != null)) {
      if (!state.projects.any((project) =>
          project.id == parcel.reservedByProjectId && project.landParcelId == parcel.id)) {
        throw StateError('地块预留记录没有对应的建设项目：${parcel.id}');
      }
    }
    final buildingIds = <String>{};
    final buildingKeys = <String>{};
    for (final building in state.buildings) {
      if (building.id.trim().isEmpty || !buildingIds.add(building.id) ||
          !regionIds.contains(building.regionId) || building.level < 1 ||
          building.condition < 0 || building.condition > 100) {
        throw StateError('建筑编号、地区、等级或完好度无效：${building.id}');
      }
      if (!buildingKeys.add('${building.regionId}:${building.type.name}')) {
        throw StateError('同一地区不能重复登记同类建筑：${building.regionId}/${building.type.name}');
      }
    }
    final projectIds = <String>{};
    for (final project in state.projects) {
      if (project.id.trim().isEmpty || !projectIds.add(project.id) ||
          buildingIds.contains(project.id) || !regionIds.contains(project.regionId) ||
          project.progress < 0 || project.progress > 100 ||
          project.contractTotal < 0 || project.contractPaid < 0 ||
          project.contractPaid > project.contractTotal ||
          project.qualityScore < 0 || project.qualityScore > 100 ||
          project.contractorSkills.values.any((rank) => rank < 0 || rank > 100) ||
          project.workerIds.toSet().length != project.workerIds.length) {
        throw StateError('建设项目编号、合同、质量、进度或人员配置无效：${project.id}');
      }
      if (project.landParcelId != null &&
          !state.land.any((parcel) => parcel.id == project.landParcelId &&
              parcel.reservedByProjectId == project.id)) {
        throw StateError('建设项目与预留地块不一致：${project.id}');
      }
      if (project.contractorId != null &&
          !state.contractors.any((contractor) => contractor.id == project.contractorId)) {
        throw StateError('建设项目引用了不存在的承包方：${project.id}');
      }
      for (final workerId in project.workerIds) {
        final worker = state.society.people.where((person) => person.id == workerId).firstOrNull;
        if (worker == null) {
          throw StateError('建设项目引用了不存在的施工人员：${project.id}/$workerId');
        }
      }
    }
    final stockRegionIds = <String>{};
    for (final stock in state.stocks) {
      if (!regionIds.contains(stock.regionId) || !stockRegionIds.add(stock.regionId)) {
        throw StateError('材料库存地区不存在或重复：${stock.regionId}');
      }
      if (stock.items.values.any((amount) => amount < 0)) {
        throw StateError('地区材料库存不能为负：${stock.regionId}');
      }
    }
    final eventIds = <String>{};
    for (final event in state.events) {
      if (event.id.trim().isEmpty || !eventIds.add(event.id) ||
          event.day < 0 || event.type.trim().isEmpty) {
        throw StateError('世界事件编号或日期无效：${event.id}');
      }
    }
    final healthIds = <String>{};
    for (final record in state.health) {
      if (!householdIds.contains(record.householdId) ||
          !healthIds.add(record.householdId) ||
          record.diseaseBurden < 0 || record.diseaseBurden > 100 ||
          record.sanitation < 0 || record.sanitation > 100 ||
          record.nutrition < 0 || record.nutrition > 100) {
        throw StateError('人口健康记录无效：${record.householdId}');
      }
    }
    final contractorIds = <String>{};
    for (final contractor in state.contractors) {
      if (contractor.id.trim().isEmpty || !contractorIds.add(contractor.id) ||
          !regionIds.contains(contractor.regionId) || contractor.availableLabor < 0 ||
          contractor.skills.values.any((rank) => rank < 0 || rank > 100)) {
        throw StateError('承包方编号、资质或地区数据无效：${contractor.id}');
      }
    }
  }

  IntegratedWorldState _syncLand(IntegratedWorldState state) {
    if (state.land.isEmpty) return state;
    final homes = state.society.households.map((home) {
      final owned = state.land.where((parcel) =>
          parcel.ownerId == home.id && parcel.regionId == home.regionId).toList();
      if (owned.isEmpty) {
        return home.copyWith(
          farmland: 0,
          cultivatedArea: 0,
          hasLandRight: false,
          landQuality: 50,
        );
      }
      final farm = owned.where((parcel) => parcel.use == WorldLandUse.farmland).toList();
      final farmArea = farm.fold<int>(0, (sum, parcel) => sum + parcel.area);
      final weightedQuality = farmArea == 0
          ? 50
          : farm.fold<int>(0, (sum, parcel) => sum + parcel.area * (parcel.quality + parcel.irrigation ~/ 4).clamp(0, 100)) ~/ farmArea;
      return home.copyWith(
        farmland: farmArea,
        cultivatedArea: farmArea,
        landQuality: weightedQuality,
        hasLandRight: true,
      );
    }).toList();
    return IntegratedWorldState(
      society: SocietyWorldState(
        day: state.society.day,
        people: state.society.people,
        households: homes,
        regions: state.society.regions,
        tasks: state.society.tasks,
        completedTaskIds: state.society.completedTaskIds,
        weatherSeed: state.society.weatherSeed,
        taxCost: state.society.taxCost,
        version: state.society.version,
        couplingVersion: state.society.couplingVersion,
      ),
      land: state.land,
      buildings: state.buildings,
      projects: state.projects,
      stocks: state.stocks,
      health: state.health,
      contractors: state.contractors,
      events: state.events,
      schemaVersion: state.schemaVersion,
      map: state.map,
      economy: state.economy,
    );
  }

  WorldTransactionResult execute({
    required IntegratedWorldState initial,
    required String transactionId,
    required List<WorldIntent> intents,
    bool advanceDay = true,
  }) {
    if (transactionId.trim().isEmpty) throw ArgumentError('世界事务编号不能为空');
    _validate(initial);
    final intentIds = <String>{};
    for (final intent in intents) {
      if (!intentIds.add(intent.id)) throw StateError('事务内意图编号重复：${intent.id}');
    }

    var working = _syncLand(initial);
    var economy = working.economy;
    final society = working.society;
    final people = society.people.toList();
    final tasks = society.tasks.toList();
    final regions = society.regions.toList();
    final parcels = working.land.toList();
    final buildings = working.buildings.toList();
    final projects = working.projects.toList();
    final contractors = working.contractors.toList();
    final stocks = working.stocks.toList();
    final events = working.events.toList();
    final summaries = <String>[];

    SocietyRegion regionById(String id) =>
        regions.firstWhere((region) => region.id == id, orElse: () => throw StateError('地区不存在：$id'));
    WorldLandParcel parcelById(String? id) =>
        parcels.firstWhere((parcel) => parcel.id == id, orElse: () => throw StateError('地块不存在：$id'));
    WorldResourceStock stockByRegion(String id) {
      final index = stocks.indexWhere((stock) => stock.regionId == id);
      if (index < 0) throw StateError('地区材料库存未初始化：$id');
      return stocks[index];
    }
    void replaceRegion(SocietyRegion updated) {
      final index = regions.indexWhere((item) => item.id == updated.id);
      final previous = regions[index];
      regions[index] = updated;
      final delta = updated.treasury - previous.treasury;
      if (delta != 0) {
        economy = const WorldEconomyEngine().recordFiscal(
          state: economy,
          id: '$transactionId:fiscal:${economy.fiscalEntries.length}',
          day: society.day,
          regionId: updated.id,
          category: 'world_transaction',
          amount: delta,
          balanceAfter: updated.treasury,
          referenceId: transactionId,
        );
      }
    }
    void replaceParcel(WorldLandParcel updated) {
      final index = parcels.indexWhere((item) => item.id == updated.id);
      parcels[index] = updated;
    }
    void replaceStock(WorldResourceStock updated) {
      final index = stocks.indexWhere((item) => item.regionId == updated.regionId);
      stocks[index] = updated;
    }
    void replaceProject(SocietyConstructionProject updated) {
      final index = projects.indexWhere((item) => item.id == updated.id);
      projects[index] = updated;
    }
    void replaceBuilding(SocietyBuilding updated) {
      final index = buildings.indexWhere((item) => item.id == updated.id);
      buildings[index] = updated;
    }
    void addEvent(WorldIntent intent, String type, String summary) {
      events.add(WorldEventRecord(
        id: '$transactionId:${intent.id}:$type:${events.length}',
        day: society.day,
        type: type,
        summary: summary,
        subjectId: intent.projectId ?? intent.buildingId ?? intent.parcelId ??
            intent.societyTask?.id ?? intent.personId,
      ));
      summaries.add(summary);
    }

    for (final intent in intents) {
      final region = regionById(intent.regionId);
      final crew = intent.actorIds.map((id) =>
          people.firstWhere((person) => person.id == id, orElse: () => throw StateError('人物不存在：$id'))).toList();
      if (crew.any((person) => person.regionId != intent.regionId)) {
        throw StateError('施工、验收或土地操作人员必须位于目标地区');
      }
      final crewSkills = _skillTotals(people, intent.actorIds);
      switch (intent.type) {
        case WorldIntentType.scheduleSocietyTask:
          final task = intent.societyTask;
          if (task == null || task.regionId != intent.regionId ||
              task.actorIds.isEmpty || task.actorIds.toSet().length != task.actorIds.length ||
              task.actorIds.toSet().difference(intent.actorIds.toSet()).isNotEmpty ||
              intent.actorIds.toSet().difference(task.actorIds.toSet()).isNotEmpty) {
            throw StateError('任务意图缺少有效任务、地区或人员');
          }
          if (tasks.any((item) => item.id == task.id) ||
              society.completedTaskIds.contains(task.id)) {
            throw StateError('任务编号已存在或已完成：${task.id}');
          }
          for (final actorId in task.actorIds) {
            final person = people.firstWhere((item) => item.id == actorId,
                orElse: () => throw StateError('任务人员不存在：$actorId'));
            if (!person.active || person.regionId != task.regionId || person.energy <= 0 ||
                (task.action == SocietyAction.trainSkill && person.energy < 2)) {
              throw StateError('任务人员不在岗或不属于任务地区：$actorId');
            }
          }
          if (task.dependsOn.any((dependency) =>
              !tasks.any((item) => item.id == dependency) &&
              !society.completedTaskIds.contains(dependency))) {
            throw StateError('任务存在未登记的前置依赖：${task.id}');
          }
          if (task.action == SocietyAction.transferLand) {
            throw StateError('土地权属必须通过地块事务转让，不能直接修改家庭耕地数字');
          }
          var scheduledTask = task;
          if (task.action == SocietyAction.transport ||
              task.action == SocietyAction.migrate) {
            final targetId = task.targetRegionId;
            if (targetId == null || targetId == task.regionId) {
              throw StateError('跨地区任务必须指定不同的目的地区');
            }
            if (working.map.nodes.isEmpty) {
              throw StateError('世界地图尚未建立，不能安排跨地区任务');
            }
            {
              final route = working.map.shortestRoute(task.regionId, targetId);
              if (route == null || route.distance <= 0) {
                throw StateError('当前地图没有连接这两个地区的可用道路');
              }
                            scheduledTask = task.copyWith(
                routeCost: route.travelCost,
                routeToll: route.toll,
                routeDanger: _routeDanger(working, route),
                travelDays: ((route.travelCost + 1) ~/ 2).clamp(1, 999).toInt(),
              );
            }
          }
          tasks.add(scheduledTask);
          addEvent(intent, 'task_scheduled', '任务 ${task.id} 已进入统一世界任务队列');
          break;

        case WorldIntentType.manageEconomy:
          final action = intent.economyIntent;
          if (action == null) throw StateError('经济事务缺少明确操作意图');
          if (action.action == WorldEconomyAction.createLease) {
            if (action.parcelId == null) throw StateError('土地租赁缺少地块编号');
            final parcel = parcelById(action.parcelId);
            final ownerAccount = economy.accounts.where((item) => item.id == action.accountId).firstOrNull;
            final tenantAccount = economy.accounts.where((item) => item.id == action.counterpartyAccountId).firstOrNull;
            if (ownerAccount == null || tenantAccount == null ||
                ownerAccount.ownerId != parcel.ownerId ||
                tenantAccount.regionId != parcel.regionId ||
                parcel.regionId != intent.regionId ||
                parcel.use != WorldLandUse.farmland || parcel.reservedByProjectId != null) {
              throw StateError('出租权、承租地区或地块用途不符合土地租赁条件');
            }
          }
          if (action.action == WorldEconomyAction.registerEmployment) {
            final person = people.where((item) => item.id == action.personId).firstOrNull;
            final employer = economy.accounts.where((item) => item.id == action.accountId).firstOrNull;
            final employeeAccount = economy.accounts.where((item) => item.id == action.counterpartyAccountId).firstOrNull;
            if (person == null || !person.active || person.regionId != intent.regionId ||
                employer == null || employer.regionId != intent.regionId ||
                employeeAccount == null || employeeAccount.regionId != intent.regionId ||
                (employeeAccount.ownerId != person.id && employeeAccount.ownerId != person.householdId) ||
                action.employerId == null || action.employerId != employer.ownerId) {
              throw StateError('雇佣登记要求人物、雇主和工资账户位于同一地区且权属一致');
            }
          }
          if (action.action == WorldEconomyAction.endEmployment) {
            final contract = economy.employment.where((item) => item.id == action.id && item.active).firstOrNull;
            if (contract == null || contract.regionId != intent.regionId) {
              throw StateError('待终止雇佣合同不属于当前地区');
            }
          }
          WorldContractPenalty? penaltyBefore;
          if (action.action == WorldEconomyAction.payContractPenalty) {
            penaltyBefore = economy.contractPenalties.where((item) => item.id == action.penaltyId).firstOrNull;
            if (penaltyBefore == null || penaltyBefore.regionId != intent.regionId) {
              throw StateError('违约赔偿不属于当前地区或记录不存在');
            }
          }
          final economyResult = const WorldEconomyEngine().apply(
            initial: economy, intent: action, day: society.day,
          );
          economy = economyResult.state;
          final paidPenalty = penaltyBefore;
          if (paidPenalty != null) {
            final penaltyAfter = economy.contractPenalties.firstWhere((item) => item.id == paidPenalty.id);
            final paid = penaltyAfter.paidAmount - paidPenalty.paidAmount;
            if (paid > 0) {
              final penaltyRegion = regionById(paidPenalty.regionId);
              replaceRegion(penaltyRegion.copyWith(treasury: penaltyRegion.treasury + paid));
            }
          }
          if (action.action == WorldEconomyAction.createLease && action.parcelId != null) {
            final ownerAccount = economy.accounts.firstWhere((item) => item.id == action.accountId);
            final custodyIndex = economy.landCustody.indexWhere((item) => item.parcelId == action.parcelId);
            final custody = WorldLandCustody(
              parcelId: action.parcelId!, ownerHouseholdId: ownerAccount.ownerId,
              regionId: intent.regionId, status: 'leased', sinceDay: society.day,
              tenantHouseholdId: economy.accounts.firstWhere((item) => item.id == action.counterpartyAccountId).ownerId,
            );
            final custodyRecords = economy.landCustody.toList();
            if (custodyIndex >= 0) {
              custodyRecords[custodyIndex] = custody;
            } else {
              custodyRecords.add(custody);
            }
            economy = economy.copyWith(landCustody: custodyRecords);
          }
          summaries.addAll(economyResult.summaries);
          addEvent(intent, 'economy_intent', economyResult.summaries.join('；'));
          break;

        case WorldIntentType.allocatePersonSkills:
          if (intent.personId == null || intent.skillAllocation == null || intent.actorIds.length != 1 || intent.actorIds.single != intent.personId) {
            throw StateError('技能配置意图缺少唯一人物或技能分配');
          }
          final personIndex = people.indexWhere((person) => person.id == intent.personId);
          if (personIndex < 0) throw StateError('技能配置人物不存在：${intent.personId}');
          people[personIndex] = people[personIndex].allocateSkills(intent.skillAllocation!);
          addEvent(intent, 'person_skills_allocated', '${people[personIndex].name} 的专项技能配置已更新');
          break;

        case WorldIntentType.startConstruction:
          if (intent.projectId == null || intent.buildingType == null || intent.parcelId == null) {
            throw StateError('建设申请缺少项目、建筑类型或地块编号');
          }
          if (projects.any((project) => project.id == intent.projectId) ||
              buildings.any((building) => building.id == intent.projectId)) {
            throw StateError('建设项目编号已存在：${intent.projectId}');
          }
          final parcel = parcelById(intent.parcelId);
          if (parcel.regionId != intent.regionId) throw StateError('建设地块不属于目标地区');
          final landRight = parcel.ownerId == intent.requesterId ||
              (parcel.title != WorldLandTitle.private && intent.authorized);
          if (!landRight) throw StateError('土地权属或授权不足');
          if (parcel.reservedByProjectId != null ||
              parcel.use != WorldLandUse.wilderness) {
            throw StateError('地块用途或占用状态不允许开工');
          }
          final contractor = intent.delegated
              ? working.contractors.where((item) => item.id == intent.contractorId && item.active).firstOrNull
              : null;
          if (intent.delegated && contractor == null) throw StateError('委托承包方不存在或不可用');
          if (intent.delegated && contractor!.regionId != intent.regionId) {
            throw StateError('承包方不在目标地区，尚无跨地区施工合同');
          }
          final requiredLabor = _construction.quote(intent.buildingType!).minimumLabor;
          if (!intent.delegated && (crew.length < requiredLabor || crew.any((person) => !person.active || person.energy < 2))) {
            throw StateError('自建工程人员精力不足');
          }
          if (intent.delegated) {
            final reserved = projects.where((project) =>
                project.delegated && project.contractorId == contractor!.id)
                .fold<int>(0, (sum, project) =>
                    sum + _construction.quote(project.type).minimumLabor);
            if (contractor!.availableLabor - reserved < requiredLabor) {
              throw StateError('承包方可用劳动力已被其他工程占用');
            }
          } else {
            final reservedWorkers = projects.where((project) =>
                !project.delegated && project.regionId == intent.regionId)
                .expand((project) => project.workerIds).toSet();
            if (intent.actorIds.any(reservedWorkers.contains)) {
              throw StateError('施工人员已被其他工程占用');
            }
          }
          final contractorSkills = <SocietySkill, int>{};
          if (contractor != null) {
            for (final entry in contractor.skills.entries) {
              final skill = _skillByName(entry.key);
              if (skill != null) contractorSkills[skill] = entry.value;
            }
          }
          final stock = stockByRegion(intent.regionId);
          final population = society.households.where((home) => home.regionId == intent.regionId)
              .fold<int>(0, (sum, home) => sum + home.population);
          final context = SocietyConstructionContext(
            regionId: intent.regionId,
            population: population,
            availableLabor: intent.delegated ? contractor!.availableLabor : crew.where((person) => person.energy >= 2).length,
            treasury: region.treasury,
            materials: stock.items,
            skills: intent.delegated ? contractorSkills : crewSkills,
            buildings: buildings,
            order: region.order,
            hasLandRight: landRight,
            officialAuthorization: intent.authorized,
          );
          final quote = _construction.quote(intent.buildingType!);
          if (parcel.area < quote.minimumLandArea) throw StateError('地块面积不足以容纳该建筑');
          final result = _construction.start(
            projectId: intent.projectId!,
            type: intent.buildingType!,
            context: context,
            delegated: intent.delegated,
            contractorSkills: contractorSkills,
          );
          replaceRegion(region.copyWith(treasury: result.treasuryAfter));
          replaceStock(stock.copyWith(items: result.materialsAfter));
          final constructionQuote = _construction.quote(intent.buildingType!);
          final contractDurationDays = constructionQuote.minimumLabor * 6 > 14
              ? constructionQuote.minimumLabor * 6
              : 14;
          projects.add(result.project.copyWith(
            landParcelId: parcel.id,
            contractorId: contractor?.id,
            workerIds: intent.delegated ? const [] : intent.actorIds,
            contractStartDay: intent.delegated ? society.day : 0,
            contractDueDay: intent.delegated ? society.day + contractDurationDays : 0,
          ));
          if (!intent.delegated) {
            for (final worker in crew) {
              final index = people.indexWhere((person) => person.id == worker.id);
              people[index] = worker.copyWith(
                energy: worker.energy - 1,
                experience: worker.experience + 1,
                workload: worker.workload + 1,
              );
            }
          }
          replaceParcel(parcel.copyWith(
            use: WorldLandUse.constructionSite,
            reservedByProjectId: intent.projectId,
          ));
          addEvent(intent, 'construction_started', result.message);
          break;

        case WorldIntentType.advanceConstruction:
          final project = projects.where((item) => item.id == intent.projectId).firstOrNull;
          if (project == null) throw StateError('建设项目不存在：${intent.projectId}');
          if (project.regionId != intent.regionId) throw StateError('工程不属于当前施工地区');
          final contractor = project.delegated
              ? working.contractors.where((item) => item.id == project.contractorId && item.active).firstOrNull
              : null;
          if (project.delegated && contractor == null) throw StateError('承包方已不可用，工程暂停');
          final assignedWorkerIds = project.delegated
              ? const <String>[]
              : (project.workerIds.isEmpty ? intent.actorIds : project.workerIds);
          final assignedWorkers = assignedWorkerIds.map((id) =>
              people.firstWhere((person) => person.id == id,
                  orElse: () => throw StateError('施工人员不存在：$id'))).toList();
          if (!project.delegated && (assignedWorkers.length < _construction.quote(project.type).minimumLabor ||
              assignedWorkers.any((person) => !person.active || person.energy < 2 ||
                  person.regionId != project.regionId))) {
            throw StateError('工程分配人员不足、离岗或精力不足');
          }
          final workerSkills = project.delegated
              ? {for (final skill in SocietySkill.values) skill: contractor!.skills[skill.name] ?? 0}
              : _skillTotals(people, assignedWorkerIds);
          final reservedContractorLabor = project.delegated
              ? projects.where((item) => item.id != project.id &&
                    item.delegated && item.contractorId == project.contractorId)
                  .fold<int>(0, (sum, item) =>
                    sum + _construction.quote(item.type).minimumLabor)
              : 0;
          final labor = project.delegated
              ? contractor!.availableLabor - reservedContractorLabor
              : assignedWorkers.where((person) => person.active && person.energy >= 2).length;
          final advanced = _construction.advance(
            project,
            availableLabor: labor,
            workerSkills: workerSkills,
          );
          var contractPaid = project.contractPaid;
          var qualityScore = project.qualityScore;
          if (project.delegated && project.contractTotal > 0) {
            final payablePercent = advanced.progress >= 75 ? 90 :
                advanced.progress >= 50 ? 80 :
                advanced.progress >= 25 ? 60 : 30;
            final cumulativeDue = (project.contractTotal * payablePercent + 99) ~/ 100;
            final installment = cumulativeDue - contractPaid;
            if (installment > 0) {
              final paymentRegion = regionById(project.regionId);
              if (paymentRegion.treasury < installment) {
                throw StateError('委托工程达到付款节点，但地区财政不足，工程暂停且本次事务回滚');
              }
              replaceRegion(paymentRegion.copyWith(treasury: paymentRegion.treasury - installment));
              contractPaid += installment;
            }
            final requirements = _construction.quote(project.type).minimumSkills;
            final requiredTotal = requirements.values.fold<int>(0, (sum, value) => sum + value);
            final actualTotal = requirements.keys.fold<int>(0, (sum, skill) =>
                sum + (project.contractorSkills[skill.name] ?? 0));
            final skillScore = (actualTotal * 100 ~/
                (requiredTotal <= 0 ? 1 : requiredTotal)).clamp(0, 100).toInt();
            qualityScore = ((skillScore + contractor!.reputation) ~/ 2)
                .clamp(0, 100).toInt();
          }
          replaceProject(advanced.copyWith(contractPaid: contractPaid, qualityScore: qualityScore));
          for (final worker in assignedWorkers) {
            final index = people.indexWhere((person) => person.id == worker.id);
            people[index] = worker.copyWith(
              energy: worker.energy - 1,
              experience: worker.experience + 1,
              workload: worker.workload + 1,
            );
          }
          addEvent(intent, 'construction_progress', '工程 ${project.id} 进度达到 ${advanced.progress}%');
          break;

        case WorldIntentType.commissionConstruction:
          final foundProject = projects.where((item) => item.id == intent.projectId).firstOrNull;
          if (foundProject == null) throw StateError('待验收工程不存在');
          var project = foundProject;
          if (project.regionId != intent.regionId) throw StateError('验收人员不在工程所属地区');
          if (crew.isEmpty || crew.any((person) => !person.active || person.energy < 1)) {
            throw StateError('竣工验收需要精力充足的现场验收人员');
          }
          if (project.delegated && project.qualityScore < 70) {
            final penaltyAmount = project.penaltyAmount > 0
                ? project.penaltyAmount
                : ((project.contractTotal * 10 + 99) ~/ 100).clamp(1, 999999);
            project = project.copyWith(
              defaulted: true,
              defaultedDay: project.defaultedDay ?? society.day,
              penaltyAmount: penaltyAmount,
              rectificationRequired: true,
            );
            replaceProject(project);
            final defaultedContractorId = project.contractorId;
            if (defaultedContractorId == null) {
              throw StateError('委托工程缺少承包方编号，不能登记违约赔偿');
            }
            if (!economy.contractPenalties.any((item) => item.projectId == project.id)) {
              economy = economy.copyWith(contractPenalties: [
                ...economy.contractPenalties,
                WorldContractPenalty(
                  id: 'construction-penalty:${project.id}',
                  projectId: project.id, contractorId: defaultedContractorId,
                  regionId: project.regionId, amount: penaltyAmount,
                  dueDay: society.day + 30,
                ),
              ]);
              final contractorIndex = contractors.indexWhere((item) => item.id == defaultedContractorId);
              if (contractorIndex >= 0) {
                contractors[contractorIndex] = contractors[contractorIndex].copyWith(
                  reputation: contractors[contractorIndex].reputation - 10,
                );
              }
            }
            addEvent(intent, 'construction_defaulted', '工程${project.id}质量未达标，已登记整改要求与违约赔偿$penaltyAmount');
            summaries.add('工程${project.id}暂不验收：质量${project.qualityScore}/100，违约赔偿$penaltyAmount已登记');
            break;
          }
          if (project.delegated && project.rectificationRequired) {
            throw StateError('委托工程仍有未完成整改要求');
          }
          if (project.delegated && project.contractTotal > project.contractPaid) {
            final remainingPayment = project.contractTotal - project.contractPaid;
            final paymentRegion = regionById(project.regionId);
            if (paymentRegion.treasury < remainingPayment) {
              throw StateError('质量合格但财政不足以支付合同验收尾款，本次事务回滚');
            }
            replaceRegion(paymentRegion.copyWith(treasury: paymentRegion.treasury - remainingPayment));
            project = project.copyWith(
              contractPaid: project.contractTotal,
              qualityAccepted: true,
            );
            replaceProject(project);
          }
          if (project.delegated && !project.qualityAccepted) {
            project = project.copyWith(qualityAccepted: true);
            replaceProject(project);
          }
          final commissioned = _construction.commission(project, inspectorSkills: crewSkills);
          buildings.add(commissioned);
          projects.removeWhere((item) => item.id == project.id);
          if (project.landParcelId != null) {
            final parcel = parcelById(project.landParcelId);
            replaceParcel(parcel.copyWith(
              use: _landUseFor(project.type),
              clearReservation: true,
            ));
          }
          final currentRegion = regionById(project.regionId);
          final effect = _commissionEffect(project.type, currentRegion);
          replaceRegion(effect);
          for (final inspector in crew) {
            final index = people.indexWhere((person) => person.id == inspector.id);
            people[index] = inspector.copyWith(
              energy: inspector.energy - 1,
              experience: inspector.experience + 1,
              workload: inspector.workload + 1,
            );
          }
          addEvent(intent, 'building_commissioned', '建筑 ${commissioned.id} 已验收并投入使用');
          if (project.delegated) {
            events.add(WorldEventRecord(
              id: '$transactionId:${intent.id}:contract-accepted',
              day: society.day,
              type: 'construction_contract_accepted',
              summary: '委托合同${project.id}质量验收通过，合同款已结清',
              subjectId: project.id,
            ));
          }
          break;

        case WorldIntentType.rectifyConstruction:
          final project = projects.where((item) => item.id == intent.projectId).firstOrNull;
          if (project == null || !project.delegated || !project.defaulted ||
              !project.rectificationRequired) {
            throw StateError('当前工程没有待执行的委托整改任务');
          }
          final contractorIndex = contractors.indexWhere((item) =>
              item.id == project.contractorId && item.active);
          if (contractorIndex < 0) throw StateError('整改承包方不可用');
          if (project.rectificationAttempts >= 3) throw StateError('工程整改次数已达合同上限');
          if (crew.isEmpty || (crewSkills[SocietySkill.engineering] ?? 0) < 2) {
            throw StateError('整改验收需要至少一名工程技能2级人员');
          }
          final rectifiedQuality = (project.qualityScore + 15).clamp(0, 70).toInt();
          final rectificationComplete = rectifiedQuality >= 70;
          replaceProject(project.copyWith(
            qualityScore: rectifiedQuality,
            rectificationAttempts: project.rectificationAttempts + 1,
            rectificationRequired: !rectificationComplete,
          ));
          contractors[contractorIndex] = contractors[contractorIndex].copyWith(
            reputation: contractors[contractorIndex].reputation + 5,
          );
          addEvent(intent, 'construction_rectified',
              '工程${project.id}整改后质量达到$rectifiedQuality/70，整改${project.rectificationAttempts + 1}次');
          break;

        case WorldIntentType.repairBuilding:
          final building = buildings.where((item) => item.id == intent.buildingId).firstOrNull;
          if (building == null) throw StateError('待修缮建筑不存在');
          if (building.regionId != intent.regionId) throw StateError('建筑不属于当前修缮地区');
          if (crew.isEmpty || crew.any((person) => !person.active || person.energy < 2)) {
            throw StateError('修缮需要精力充足的营造人员');
          }
          final stock = stockByRegion(intent.regionId);
          final result = _construction.repair(
            building,
            repairSkill: crewSkills[SocietySkill.construction] ?? 0,
            materials: stock.items,
            treasury: region.treasury,
          );
          replaceBuilding(result.building);
          replaceStock(stock.copyWith(items: result.materialsAfter));
          replaceRegion(region.copyWith(treasury: result.treasuryAfter));
          for (final worker in crew) {
            final index = people.indexWhere((person) => person.id == worker.id);
            people[index] = worker.copyWith(
              energy: worker.energy - 1,
              experience: worker.experience + 1,
              workload: worker.workload + 1,
            );
          }
          addEvent(intent, 'building_repaired', '建筑 ${building.id} 修缮完成，状态恢复至 ${result.building.condition}%');
          break;

        case WorldIntentType.upgradeBuilding:
          final building = buildings.where((item) => item.id == intent.buildingId).firstOrNull;
          if (building == null) throw StateError('待升级建筑不存在');
          if (building.regionId != intent.regionId) throw StateError('建筑不属于当前升级地区');
          final stock = stockByRegion(intent.regionId);
          if (crew.any((person) => !person.active || person.energy < 2)) {
            throw StateError('升级人员必须在岗且精力不少于2');
          }
          final result = _construction.upgrade(
            building,
            availableLabor: crew.length,
            constructionSkill: crewSkills[SocietySkill.construction] ?? 0,
            treasury: region.treasury,
            materials: stock.items,
          );
          replaceBuilding(result.building);
          replaceStock(stock.copyWith(items: result.materialsAfter));
          final upgradedRegion = _commissionEffect(building.type, region);
          replaceRegion(upgradedRegion.copyWith(treasury: result.treasuryAfter));
          for (final worker in crew.where((person) => person.energy >= 2)) {
            final index = people.indexWhere((person) => person.id == worker.id);
            people[index] = worker.copyWith(
              energy: worker.energy - 1,
              experience: worker.experience + 1,
              workload: worker.workload + 1,
            );
          }
          addEvent(intent, 'building_upgraded', '建筑 ${building.id} 已升级至 ${result.building.level}级');
          break;

        case WorldIntentType.transferLand:
          if (intent.parcelId == null || intent.targetOwnerId == null || intent.targetOwnerId!.trim().isEmpty) {
            throw StateError('土地转让缺少地块或受让人');
          }
          final parcel = parcelById(intent.parcelId);
          if (parcel.regionId != intent.regionId) throw StateError('地块不属于当前转让地区');
          final recipient = society.households.where(
            (home) => home.id == intent.targetOwnerId,
          ).firstOrNull;
          if (recipient == null || recipient.regionId != parcel.regionId) {
            throw StateError('土地受让人必须是同一地区的已登记家庭');
          }
          if (parcel.ownerId != intent.requesterId || parcel.title != WorldLandTitle.private) {
            throw StateError('只有登记权利人可以转让私人土地');
          }
          if (parcel.reservedByProjectId != null) throw StateError('建设中的土地不能转让');
          replaceParcel(parcel.copyWith(ownerId: intent.targetOwnerId));
          addEvent(intent, 'land_transferred', '地块 ${parcel.id} 已转让给 ${intent.targetOwnerId}');
          break;

        case WorldIntentType.changeLandUse:
          if (intent.parcelId == null || intent.landUse == null) throw StateError('土地用途变更参数不足');
          final parcel = parcelById(intent.parcelId);
          if (parcel.regionId != intent.regionId) throw StateError('地块不属于当前用途变更地区');
          final canUse = parcel.ownerId == intent.requesterId ||
              (parcel.title != WorldLandTitle.private && intent.authorized);
          if (!canUse) throw StateError('土地用途变更缺少权属或审批');
          if (parcel.reservedByProjectId != null) throw StateError('建设占用地块不能变更用途');
          if (intent.landUse == WorldLandUse.farmland && parcel.quality < 20) {
            throw StateError('地力低于20，不能直接登记为耕地');
          }
          replaceParcel(parcel.copyWith(use: intent.landUse));
          addEvent(intent, 'land_use_changed', '地块 ${parcel.id} 用途变更为 ${intent.landUse!.name}');
          break;
      }
    }

    working = IntegratedWorldState(
      society: SocietyWorldState(
        day: society.day,
        people: people,
        households: society.households,
        regions: regions,
        tasks: tasks,
        completedTaskIds: society.completedTaskIds,
        weatherSeed: society.weatherSeed,
        taxCost: society.taxCost,
        version: society.version,
        couplingVersion: society.couplingVersion,
      ),
      land: parcels,
      buildings: buildings,
      projects: projects,
      stocks: stocks,
      health: working.health,
      contractors: contractors,
      events: events,
      schemaVersion: working.schemaVersion,
      map: working.map,
      economy: economy,
    );
    working = _syncLand(working);
    working = _syncConstructionDemand(working);

    if (advanceDay) {
      final eligibleTasks = <SocietyTask>[];
      final blockedTasks = <SocietyTask>[];
      for (final task in working.society.tasks) {
        if (task.action == SocietyAction.transferLand) {
          blockedTasks.add(task);
          summaries.add('${task.id}:旧式家庭面积转让已停用，请改用地块权属事务');
          continue;
        }
        if (task.action == SocietyAction.transport ||
            task.action == SocietyAction.migrate) {
          if (task.targetRegionId == null ||
              task.targetRegionId == task.regionId) {
            blockedTasks.add(task);
            summaries.add('${task.id}:跨地区路线参数无效，任务延期');
            continue;
          }
          if (working.map.nodes.isEmpty) {
            blockedTasks.add(task);
            summaries.add('${task.id}:世界地图未配置，跨地区任务延期');
            continue;
          }
          {
            final route = working.map.shortestRoute(task.regionId, task.targetRegionId!);
            if (route == null || route.distance <= 0) {
              blockedTasks.add(task);
              summaries.add('${task.id}:道路中断或目的地区不可达，任务延期');
              continue;
            }
            final routeDefense = working.buildings.where((building) =>
                route.regionIds.contains(building.regionId) &&
                (building.type == SocietyBuildingType.wall ||
                    building.type == SocietyBuildingType.fortress ||
                    building.type == SocietyBuildingType.castle ||
                    building.type == SocietyBuildingType.city))
                .fold<int>(0, (sum, building) =>
                    sum + building.level *
                        (building.type == SocietyBuildingType.wall ? 3 :
                            building.type == SocietyBuildingType.fortress ? 6 :
                            building.type == SocietyBuildingType.castle ? 8 : 12) *
                        building.condition ~/ 100);
            final requiredTravelDays = ((route.travelCost + 1) ~/ 2)
                .clamp(1, 999).toInt();
            final previousRequiredDays = task.routeCost <= 0
                ? 0
                : ((task.routeCost + 1) ~/ 2);
            final elapsedTravelDays = (previousRequiredDays - task.travelDays)
                .clamp(0, 999).toInt();
            final remainingTravelDays =
                (requiredTravelDays - elapsedTravelDays).clamp(1, 999).toInt();
            final routedTask = task.copyWith(
              routeCost: route.travelCost,
              routeToll: route.toll,
              routeDanger: (route.danger - routeDefense).clamp(0, 100).toInt(),
            );
            if (remainingTravelDays > 1) {
              blockedTasks.add(routedTask.copyWith(
                travelDays: remainingTravelDays - 1,
              ));
              summaries.add('${task.id}:沿路行进中，尚需 ${remainingTravelDays - 1} 日');
              continue;
            }
            eligibleTasks.add(routedTask.copyWith(travelDays: 1));
            continue;
          }
        }
        if (task.action == SocietyAction.trainSkill && task.trainingSkill != null) {
          final hasFacility = working.buildings.any((building) =>
            building.regionId == task.regionId &&
            building.condition >= 40 &&
            _trainingFacilitySupports(building.type, task.trainingSkill!));
          if (!hasFacility) {
            blockedTasks.add(task);
            summaries.add('${task.id}:缺少合格学舍或工坊，训练延期');
            continue;
          }
        }
        eligibleTasks.add(task);
      }
      final settlement = const SocietySimulationEngine().settleDay(
        SocietyWorldState(
          day: working.society.day,
          people: working.society.people,
          households: working.society.households,
          regions: working.society.regions,
          tasks: eligibleTasks,
          completedTaskIds: working.society.completedTaskIds,
          weatherSeed: working.society.weatherSeed,
          taxCost: working.society.taxCost,
          version: working.society.version,
          couplingVersion: working.society.couplingVersion,
        ),
      );
      final societyAfter = SocietyWorldState(
        day: settlement.state.day,
        people: settlement.state.people,
        households: settlement.state.households,
        regions: settlement.state.regions,
        tasks: [...settlement.state.tasks, ...blockedTasks],
        completedTaskIds: settlement.state.completedTaskIds,
        weatherSeed: settlement.state.weatherSeed,
        taxCost: settlement.state.taxCost,
        version: settlement.state.version,
        couplingVersion: settlement.state.couplingVersion,
      );
      summaries.addAll(settlement.summaries);
      final dailyEvents = settlement.summaries.asMap().entries.map((entry) =>
        WorldEventRecord(
          id: '$transactionId:day:${working.society.day}:${entry.key}',
          day: working.society.day,
          type: 'daily_simulation',
          summary: entry.value,
        )).toList();
      final economySettlement = const WorldEconomyEngine().settleDay(economy, societyAfter.day);
      economy = economySettlement.state;
      summaries.addAll(economySettlement.summaries);
      for (final entry in economySettlement.summaries.asMap().entries) {
        dailyEvents.add(WorldEventRecord(
          id: '$transactionId:day-economy:${societyAfter.day}:${entry.key}',
          day: societyAfter.day,
          type: 'economy_settlement',
          summary: entry.value,
        ));
      }
      for (final previousRegion in working.society.regions) {
        final updatedRegion = societyAfter.regions.where((item) => item.id == previousRegion.id).firstOrNull;
        if (updatedRegion != null && updatedRegion.treasury != previousRegion.treasury) {
          economy = const WorldEconomyEngine().recordFiscal(
            state: economy,
            id: '$transactionId:daily-fiscal:${economy.fiscalEntries.length}',
            day: societyAfter.day,
            regionId: updatedRegion.id,
            category: 'daily_simulation',
            amount: updatedRegion.treasury - previousRegion.treasury,
            balanceAfter: updatedRegion.treasury,
            referenceId: transactionId,
          );
        }
      }
      final previousHouseholds = working.society.households;
      for (final movedHome in societyAfter.households) {
        final previousHome = previousHouseholds.where((item) => item.id == movedHome.id).firstOrNull;
        if (previousHome == null || previousHome.regionId == movedHome.regionId) continue;
        final ownedParcels = working.land.where((parcel) =>
            parcel.regionId == previousHome.regionId &&
            parcel.use == WorldLandUse.farmland &&
            (parcel.ownerId == previousHome.id ||
                (previousHome.ownerId != 'household' && parcel.ownerId == previousHome.ownerId)));
        final custody = economy.landCustody.toList();
        for (final parcel in ownedParcels) {
          if (!custody.any((item) => item.parcelId == parcel.id)) {
            custody.add(WorldLandCustody(
              parcelId: parcel.id, ownerHouseholdId: previousHome.id,
              regionId: previousHome.regionId, status: 'unmanaged',
              sinceDay: societyAfter.day,
            ));
            final summary = '迁徙反馈：家庭${movedHome.id}迁出后，地块${parcel.id}保留原权属并转为待托管';
            summaries.add(summary);
            dailyEvents.add(WorldEventRecord(
              id: '$transactionId:migration-land:${movedHome.id}:${parcel.id}',
              day: societyAfter.day, type: 'migration_land_custody',
              summary: summary, subjectId: parcel.id,
            ));
          }
        }
        if (ownedParcels.isNotEmpty) economy = economy.copyWith(landCustody: custody);
        final memberIds = working.society.people.where((person) =>
            person.householdId == movedHome.id && person.regionId == previousHome.regionId)
            .map((person) => person.id).toSet();
        final accountOwners = <String>{movedHome.id, ...memberIds};
        if (previousHome.ownerId != 'household') accountOwners.add(previousHome.ownerId);
        final movedAccounts = economy.accounts.toList();
        var movedAccountCount = 0;
        for (var accountIndex = 0; accountIndex < movedAccounts.length; accountIndex++) {
          final account = movedAccounts[accountIndex];
          if (account.regionId == previousHome.regionId && accountOwners.contains(account.ownerId)) {
            movedAccounts[accountIndex] = account.copyWith(regionId: movedHome.regionId);
            movedAccountCount++;
          }
        }
        if (movedAccountCount > 0) {
          economy = economy.copyWith(accounts: movedAccounts);
          final summary = '迁徙反馈：家庭${movedHome.id}的$movedAccountCount个经济账户随家庭迁入${movedHome.regionId}';
          summaries.add(summary);
          dailyEvents.add(WorldEventRecord(
            id: '$transactionId:migration-accounts:${movedHome.id}',
            day: societyAfter.day, type: 'migration_economic_accounts_moved',
            summary: summary, subjectId: movedHome.id,
          ));
        }
        final leases = economy.leases.toList();
        final leaseDebts = economy.debts.toList();
        final leaseCustody = economy.landCustody.toList();
        var endedLeases = 0;
        for (var leaseIndex = 0; leaseIndex < leases.length; leaseIndex++) {
          final lease = leases[leaseIndex];
          if (!lease.active) continue;
          final tenantAccount = economy.accounts.where((item) => item.id == lease.tenantAccountId).firstOrNull;
          if (tenantAccount == null || !accountOwners.contains(tenantAccount.ownerId)) continue;
          final parcel = working.land.where((item) => item.id == lease.parcelId).firstOrNull;
          if (parcel == null || parcel.regionId != previousHome.regionId) continue;
          leases[leaseIndex] = lease.copyWith(active: false);
          final ownerAccount = economy.accounts.where((item) => item.id == lease.ownerAccountId).firstOrNull;
          if (ownerAccount != null && !leaseCustody.any((item) => item.parcelId == lease.parcelId)) {
            leaseCustody.add(WorldLandCustody(
              parcelId: lease.parcelId, ownerHouseholdId: ownerAccount.ownerId,
              regionId: parcel.regionId, status: 'available', sinceDay: societyAfter.day,
            ));
          }
          if (lease.arrears > 0 && ownerAccount != null &&
              !leaseDebts.any((item) => item.id == 'lease-arrears:${lease.id}')) {
            leaseDebts.add(WorldDebtRecord(
              id: 'lease-arrears:${lease.id}',
              borrowerAccountId: tenantAccount.id,
              lenderAccountId: ownerAccount.id,
              principal: lease.arrears, outstanding: lease.arrears,
              interestRateBps: 0, dueDay: societyAfter.day + 30,
              lastAccruedDay: societyAfter.day,
            ));
          }
          endedLeases++;
          final summary = '迁徙反馈：家庭${movedHome.id}迁出后终止地块${lease.parcelId}租赁，欠租${lease.arrears}转为独立债务';
          summaries.add(summary);
          dailyEvents.add(WorldEventRecord(
            id: '$transactionId:migration-lease:${lease.id}',
            day: societyAfter.day, type: 'migration_land_lease_ended',
            summary: summary, subjectId: lease.parcelId,
          ));
        }
        if (endedLeases > 0) {
          economy = economy.copyWith(
            leases: leases, debts: leaseDebts, landCustody: leaseCustody,
          );
        }
        final jobs = economy.employment.toList();
        var endedJobs = 0;
        for (var jobIndex = 0; jobIndex < jobs.length; jobIndex++) {
          final job = jobs[jobIndex];
          if (job.active && memberIds.contains(job.personId) && job.regionId == previousHome.regionId) {
            jobs[jobIndex] = job.end(societyAfter.day);
            endedJobs++;
          }
        }
        if (endedJobs > 0) {
          economy = economy.copyWith(employment: jobs);
          final summary = '迁徙反馈：家庭${movedHome.id}迁出，$endedJobs项原地区雇佣关系转为终止，成员进入迁入地区劳动力池';
          summaries.add(summary);
          dailyEvents.add(WorldEventRecord(
            id: '$transactionId:migration-jobs:${movedHome.id}',
            day: societyAfter.day, type: 'migration_employment_released',
            summary: summary, subjectId: movedHome.id,
          ));
        }
      }
      for (var projectIndex = 0; projectIndex < projects.length; projectIndex++) {
        final project = projects[projectIndex];
        if (!project.delegated || project.defaulted || project.progress >= 100 ||
            project.contractDueDay <= 0 || societyAfter.day <= project.contractDueDay) {
          continue;
        }
        final penaltyAmount = ((project.contractTotal * 10 + 99) ~/ 100).clamp(1, 999999);
        projects[projectIndex] = project.copyWith(
          defaulted: true,
          defaultedDay: societyAfter.day,
          penaltyAmount: penaltyAmount,
          rectificationRequired: project.qualityScore < 70,
        );
        final defaultedContractorId = project.contractorId;
        if (defaultedContractorId != null &&
            !economy.contractPenalties.any((item) => item.projectId == project.id)) {
          economy = economy.copyWith(contractPenalties: [
            ...economy.contractPenalties,
            WorldContractPenalty(
              id: 'construction-penalty:${project.id}',
              projectId: project.id, contractorId: defaultedContractorId,
              regionId: project.regionId, amount: penaltyAmount,
              dueDay: societyAfter.day + 30,
            ),
          ]);
          final contractorIndex = contractors.indexWhere((item) => item.id == project.contractorId);
          if (contractorIndex >= 0) {
            contractors[contractorIndex] = contractors[contractorIndex].copyWith(
              reputation: contractors[contractorIndex].reputation - 10,
            );
          }
        }
        final summary = '工程${project.id}超过合同期限，已登记违约赔偿$penaltyAmount并更新承包方信誉';
        summaries.add(summary);
        dailyEvents.add(WorldEventRecord(
          id: '$transactionId:contract-default:${project.id}',
          day: societyAfter.day, type: 'construction_defaulted',
          summary: summary, subjectId: project.id,
        ));
      }
      working = IntegratedWorldState(
        society: societyAfter,
        land: working.land,
        buildings: working.buildings,
        projects: projects,
        stocks: working.stocks,
        health: working.health,
        contractors: contractors,
        events: [...working.events, ...dailyEvents],
        schemaVersion: working.schemaVersion,
        map: working.map,
        economy: economy,
      );
      final treasuryBeforeEffects = working.society.regions;
      working = _applyHealthAndBuildingEffects(working);
      for (final previousRegion in treasuryBeforeEffects) {
        final updatedRegion = working.society.regions.where((item) => item.id == previousRegion.id).firstOrNull;
        if (updatedRegion != null && updatedRegion.treasury != previousRegion.treasury) {
          economy = const WorldEconomyEngine().recordFiscal(
            state: economy,
            id: '$transactionId:building-fiscal:${economy.fiscalEntries.length}',
            day: working.society.day,
            regionId: updatedRegion.id,
            category: 'building_upkeep',
            amount: updatedRegion.treasury - previousRegion.treasury,
            balanceAfter: updatedRegion.treasury,
            referenceId: transactionId,
          );
        }
      }
      working = IntegratedWorldState(
        society: working.society,
        land: working.land,
        buildings: working.buildings,
        projects: working.projects,
        stocks: working.stocks,
        health: working.health,
        contractors: working.contractors,
        events: working.events,
        schemaVersion: working.schemaVersion,
        map: working.map,
        economy: economy,
      );
      working = _syncLand(working);
    }

    working = IntegratedWorldState(
      society: working.society, land: working.land, buildings: working.buildings,
      projects: working.projects, stocks: working.stocks, health: working.health,
      contractors: working.contractors, events: working.events,
      schemaVersion: working.schemaVersion, map: working.map, economy: economy,
    );
    _validate(working);
    return WorldTransactionResult(
      state: working,
      summaries: List.unmodifiable(summaries),
    );
  }

  IntegratedWorldState _syncConstructionDemand(IntegratedWorldState state) {
    final regions = state.society.regions.map((region) {
      final demand = state.projects.where((project) => project.regionId == region.id)
          .fold<int>(0, (sum, project) =>
              sum + (_construction.quote(project.type).minimumLabor + 4) ~/ 5);
      final storageProtection = state.buildings.where((building) =>
          building.regionId == region.id &&
          building.type == SocietyBuildingType.granary)
          .fold<int>(0, (sum, building) =>
              sum + building.level * 2 * building.condition ~/ 100)
          .clamp(0, 100).toInt();
      return region.copyWith(
        constructionDemand: demand,
        storageProtection: storageProtection,
      );
    }).toList();
    return IntegratedWorldState(
      society: SocietyWorldState(
        day: state.society.day,
        people: state.society.people,
        households: state.society.households,
        regions: regions,
        tasks: state.society.tasks,
        completedTaskIds: state.society.completedTaskIds,
        weatherSeed: state.society.weatherSeed,
        taxCost: state.society.taxCost,
        version: state.society.version,
        couplingVersion: state.society.couplingVersion,
      ),
      land: state.land,
      buildings: state.buildings,
      projects: state.projects,
      stocks: state.stocks,
      health: state.health,
      contractors: state.contractors,
      events: state.events,
      schemaVersion: state.schemaVersion,
      map: state.map,
      economy: state.economy,
    );
  }

  int _routeDanger(IntegratedWorldState state, WorldRouteQuote route) {
    final routeRegions = route.regionIds.toSet();
    final fortification = state.buildings.where((building) =>
        routeRegions.contains(building.regionId) &&
        (building.type == SocietyBuildingType.wall ||
            building.type == SocietyBuildingType.fortress ||
            building.type == SocietyBuildingType.castle ||
            building.type == SocietyBuildingType.city))
        .fold<int>(0, (sum, building) {
          final protection = building.type == SocietyBuildingType.wall
              ? 3
              : building.type == SocietyBuildingType.fortress
                  ? 6
                  : building.type == SocietyBuildingType.castle
                      ? 8
                      : 12;
          return sum + building.level * protection * building.condition ~/ 100;
        });
    final strategicPressure = route.regionIds.fold<int>(0, (sum, regionId) {
      final value = state.map.nodeForRegion(regionId)?.strategicValue ?? 0;
      return sum + (value >= 85 ? 5 : value >= 65 ? 2 : 0);
    });
    return (route.danger + strategicPressure - fortification)
        .clamp(0, 100).toInt();
  }

  bool _trainingFacilitySupports(SocietyBuildingType building, SocietySkill skill) {
    switch (skill) {
      case SocietySkill.agriculture:
      case SocietySkill.commerce:
      case SocietySkill.governance:
      case SocietySkill.anatomy:
      case SocietySkill.physiology:
      case SocietySkill.publicHealth:
      case SocietySkill.tactics:
        return building == SocietyBuildingType.academy;
      case SocietySkill.medicine:
      case SocietySkill.herbalism:
      case SocietySkill.acupuncture:
        return building == SocietyBuildingType.academy ||
            building == SocietyBuildingType.infirmary;
      case SocietySkill.construction:
      case SocietySkill.craftsmanship:
      case SocietySkill.engineering:
      case SocietySkill.logistics:
      case SocietySkill.fortification:
        return building == SocietyBuildingType.workshop ||
            building == SocietyBuildingType.academy;
    }
  }

  WorldLandUse _landUseFor(SocietyBuildingType type) {
    switch (type) {
      case SocietyBuildingType.granary:
        return WorldLandUse.market;
      case SocietyBuildingType.workshop:
        return WorldLandUse.industry;
      case SocietyBuildingType.academy:
        return WorldLandUse.education;
      case SocietyBuildingType.infirmary:
        return WorldLandUse.healthcare;
      case SocietyBuildingType.wall:
      case SocietyBuildingType.fortress:
      case SocietyBuildingType.castle:
      case SocietyBuildingType.city:
        return WorldLandUse.defense;
    }
  }

  SocietyRegion _commissionEffect(SocietyBuildingType type, SocietyRegion region) {
    switch (type) {
      case SocietyBuildingType.granary:
        return region.copyWith(
          capacity: region.capacity + 50,
          storageProtection: (region.storageProtection + 2).clamp(0, 100).toInt(),
        );
      case SocietyBuildingType.workshop:
        return region.copyWith(demandBonus: region.demandBonus + 2);
      case SocietyBuildingType.academy:
      case SocietyBuildingType.infirmary:
        return region;
      case SocietyBuildingType.wall:
        return region.copyWith(order: (region.order + 3).clamp(0, 100).toInt());
      case SocietyBuildingType.fortress:
        return region.copyWith(order: (region.order + 5).clamp(0, 100).toInt());
      case SocietyBuildingType.castle:
        return region.copyWith(order: (region.order + 8).clamp(0, 100).toInt());
      case SocietyBuildingType.city:
        return region.copyWith(
          capacity: region.capacity + 100,
          order: (region.order + 15).clamp(0, 100).toInt(),
          demandBonus: region.demandBonus + 5,
        );
    }
  }

  IntegratedWorldState _applyHealthAndBuildingEffects(IntegratedWorldState state) {
    final regions = state.society.regions.toList();
    final households = state.society.households.toList();
    final healthById = {for (final item in state.health) item.householdId: item};
    final buildings = state.buildings.toList();
    final stocks = state.stocks.toList();
    final notes = <WorldEventRecord>[];
    final day = state.society.day;

    final regionalDisease = <String, List<int>>{};
    for (final home in households) {
      final record = healthById[home.id];
      if (record != null) {
        final list = regionalDisease.putIfAbsent(home.regionId, () => <int>[]);
        list.add(record.diseaseBurden);
      }
    }
    final regionalDiseaseMean = <String, int>{
      for (final entry in regionalDisease.entries)
        entry.key: entry.value.reduce((a, b) => a + b) ~/ entry.value.length,
    };

    for (var index = 0; index < households.length; index++) {
      final home = households[index];
      final old = healthById[home.id] ?? WorldHealthRecord(householdId: home.id);
      final hasClinic = buildings.any((building) =>
          building.regionId == home.regionId &&
          building.type == SocietyBuildingType.infirmary &&
          building.condition >= 40);
      final regionalMedicalStaff = state.society.people
          .where((person) => person.regionId == home.regionId && person.active);
      final medicineSkill = regionalMedicalStaff.fold<int>(
        0,
        (sum, person) => sum +
            person.skillRank(SocietySkill.medicine) +
            person.skillRank(SocietySkill.herbalism) +
            person.skillRank(SocietySkill.acupuncture),
      );
      final publicHealthSkill = regionalMedicalStaff.fold<int>(
        0,
        (sum, person) => sum +
            person.skillRank(SocietySkill.publicHealth) +
            person.skillRank(SocietySkill.anatomy) +
            person.skillRank(SocietySkill.physiology),
      );
      final nutrition = home.population <= 0
          ? 100
          : (home.grain * 100 ~/ (home.population * 5)).clamp(0, 100).toInt();
      final sanitation = (old.sanitation + (hasClinic ? 1 + publicHealthSkill ~/ 20 : 0) -
          (nutrition < 25 ? 1 : 0)).clamp(0, 100).toInt();
      final regionalExposure = (regionalDiseaseMean[home.regionId] ?? 0) >= 70 && sanitation < 60 ? 1 : 0;
      var disease = old.diseaseBurden +
          (sanitation < 40 ? 2 : 0) +
          (nutrition < 35 ? 2 : 0) +
          regionalExposure -
          (hasClinic ? 2 + medicineSkill ~/ 10 + publicHealthSkill ~/ 15 : 1);
      disease = disease.clamp(0, 100).toInt();
      if (disease >= 80 && home.population > 0) {
        final deaths = (home.population ~/ 1000).clamp(1, home.population).toInt();
        var children = home.childCount;
        var adults = home.adultCount;
        var elders = home.elderCount;
        var remaining = deaths;
        final adultDeaths = adults < remaining ? adults : remaining;
        adults -= adultDeaths;
        remaining -= adultDeaths;
        final elderDeaths = elders < remaining ? elders : remaining;
        elders -= elderDeaths;
        remaining -= elderDeaths;
        final childDeaths = children < remaining ? children : remaining;
        children -= childDeaths;
        final population = home.population - deaths;
        households[index] = home.copyWith(
          population: population,
          childCount: children,
          adultCount: adults,
          elderCount: elders,
        );
        notes.add(WorldEventRecord(
          id: 'disease:$day:${home.id}',
          day: day,
          type: 'disease_mortality',
          summary: '${home.id}因疾病负担失去$deaths名人口',
          subjectId: home.id,
        ));
      }
      healthById[home.id] = old.copyWith(
        diseaseBurden: disease,
        sanitation: sanitation,
        nutrition: nutrition,
        lastOutbreakDay: disease >= 80 ? day : old.lastOutbreakDay,
      );
    }

    for (var index = 0; index < regions.length; index++) {
      final region = regions[index];
      final regionalBuildings = buildings.where((building) =>
          building.regionId == region.id && building.condition > 0).toList();
      var treasury = region.treasury;
      var order = region.order;
      final demandBonus = region.demandBonus;
      if (day % 30 == 0) {
        for (var b = 0; b < regionalBuildings.length; b++) {
          final building = regionalBuildings[b];
          final upkeep = building.level;
          if (treasury >= upkeep) {
            treasury -= upkeep;
            regionalBuildings[b] = SocietyBuilding(
              id: building.id,
              regionId: building.regionId,
              type: building.type,
              level: building.level,
              condition: (building.condition - 1).clamp(0, 100).toInt(),
            );
          } else {
            regionalBuildings[b] = SocietyBuilding(
              id: building.id,
              regionId: building.regionId,
              type: building.type,
              level: building.level,
              condition: (building.condition - 2).clamp(0, 100).toInt(),
            );
            order = (order - 1).clamp(0, 100).toInt();
          }
        }
        for (var b = 0; b < buildings.length; b++) {
          final updated = regionalBuildings.where((item) => item.id == buildings[b].id).firstOrNull;
          if (updated != null) buildings[b] = updated;
        }
      }
      final storageProtection = regionalBuildings.where((building) =>
          building.type == SocietyBuildingType.granary)
          .fold<int>(0, (sum, building) =>
              sum + building.level * 2 * building.condition ~/ 100)
          .clamp(0, 100).toInt();
      final defense = regionalBuildings.where((building) =>
          building.type == SocietyBuildingType.wall ||
          building.type == SocietyBuildingType.fortress ||
          building.type == SocietyBuildingType.castle ||
          building.type == SocietyBuildingType.city)
          .fold<int>(0, (sum, building) =>
              sum + building.level * (building.type == SocietyBuildingType.wall ? 3 :
                  building.type == SocietyBuildingType.fortress ? 6 :
                  building.type == SocietyBuildingType.castle ? 8 : 12) * building.condition ~/ 100);
      if (day % 30 == 0 && defense >= 10) {
        order = (order + defense ~/ 10).clamp(0, 100).toInt();
      }
      regions[index] = region.copyWith(
        treasury: treasury,
        order: order,
        demandBonus: demandBonus,
        storageProtection: storageProtection,
      );
    }

    return IntegratedWorldState(
      society: SocietyWorldState(
        day: state.society.day,
        people: state.society.people,
        households: households,
        regions: regions,
        tasks: state.society.tasks,
        completedTaskIds: state.society.completedTaskIds,
        weatherSeed: state.society.weatherSeed,
        taxCost: state.society.taxCost,
        version: state.society.version,
        couplingVersion: state.society.couplingVersion,
      ),
      land: state.land,
      buildings: buildings,
      projects: state.projects,
      stocks: stocks,
      health: healthById.values.toList(),
      contractors: state.contractors,
      events: [...state.events, ...notes],
      schemaVersion: state.schemaVersion,
      map: state.map,
      economy: state.economy,
    );
  }

  List<WorldLaborSnapshot> laborByRegion(IntegratedWorldState state) {
    final result = <WorldLaborSnapshot>[];
    for (final region in state.society.regions) {
      final homes = state.society.households.where((home) => home.regionId == region.id);
      final adults = homes.fold<int>(0, (sum, home) => sum + home.adultCount);
      final diseaseLoss = homes.fold<int>(0, (sum, home) {
        final health = state.health.where((item) => item.householdId == home.id).firstOrNull;
        return sum + (health == null ? 0 : home.adultCount * health.diseaseBurden ~/ 200);
      });
      final buildingDemand = state.buildings.where((building) => building.regionId == region.id)
          .fold<int>(0, (sum, building) => sum + building.level * (
            building.type == SocietyBuildingType.workshop ? 2 :
            building.type == SocietyBuildingType.fortress ||
            building.type == SocietyBuildingType.castle ? 3 :
            building.type == SocietyBuildingType.city ? 6 : 1));
      final projectDemand = state.projects.where((project) => project.regionId == region.id)
          .fold<int>(0, (sum, project) =>
              sum + _construction.quote(project.type).minimumLabor);
      final demand = buildingDemand + projectDemand;
      result.add(WorldLaborSnapshot(
        regionId: region.id,
        totalAdults: adults,
        availableLabor: (adults - diseaseLoss - demand).clamp(0, adults).toInt(),
        buildingDemand: demand,
        diseaseLoss: diseaseLoss,
      ));
    }
    return result;
  }
}

class WorldAutoPlanner {
  const WorldAutoPlanner();

  int quoteForProject(SocietyBuildingType type) =>
      const SocietyConstructionEngine().quote(type).minimumLabor;

  List<WorldPlanProposal> propose(
    IntegratedWorldState state, {
    required String requesterId,
    bool allowDelegation = true,
  }) {
    final proposals = <WorldPlanProposal>[];
    final labor = const WorldTransactionEngine().laborByRegion(state);
    for (final region in state.society.regions) {
      final regionalBuildings = state.buildings.where((building) =>
          building.regionId == region.id).toList();
      final availablePlot = state.land.where((parcel) =>
          parcel.regionId == region.id &&
          parcel.ownerId == requesterId &&
          parcel.reservedByProjectId == null &&
          parcel.use == WorldLandUse.wilderness).firstOrNull;
      final workforce = labor.where((item) => item.regionId == region.id).firstOrNull;
      final population = state.society.households.where((home) => home.regionId == region.id)
          .fold<int>(0, (sum, home) => sum + home.population);
      final strategicValue = state.map.nodeForRegion(region.id)?.strategicValue ?? 0;
      final regionalStock = state.stocks.where((item) => item.regionId == region.id).firstOrNull;
      final repairable = regionalBuildings.where((building) => building.condition < 60).firstOrNull;
      final repairer = state.society.people.where((person) =>
          person.regionId == region.id && person.active && person.energy >= 2 &&
          person.skillRank(SocietySkill.construction) >= 3).firstOrNull;
      if (repairable != null && repairer != null && regionalStock != null &&
          region.treasury >= 5 &&
          (regionalStock.items['timber'] ?? 0) >= 5 &&
          (regionalStock.items['stone'] ?? 0) >= 5) {
        final id = 'plan:${region.id}:repair:${repairable.id}:${state.society.day}';
        proposals.add(WorldPlanProposal(
          id: id,
          rationale: '建筑完好度低于60%，建议修缮以恢复仓储、教育、医疗或城防效能',
          requiresApproval: true,
          intent: WorldIntent(
            id: id,
            type: WorldIntentType.repairBuilding,
            regionId: region.id,
            buildingId: repairable.id,
            actorIds: [repairer.id],
          ),
        ));
      }
      final granary = regionalBuildings.where((building) =>
          building.type == SocietyBuildingType.granary).firstOrNull;
      if (granary != null && granary.level < 3 &&
          region.capacity - region.warehouse < population * 2 &&
          regionalStock != null) {
        final quote = const SocietyConstructionEngine().quote(granary.type);
        final requiredSkill = 3 + granary.level * 2;
        final candidates = state.society.people.where((person) =>
            person.regionId == region.id && person.active && person.energy >= 2).toList()
          ..sort((a, b) => b.skillRank(SocietySkill.construction)
              .compareTo(a.skillRank(SocietySkill.construction)));
        final crew = <SocietyPerson>[];
        var skill = 0;
        for (final candidate in candidates) {
          if (crew.length >= quote.minimumLabor && skill >= requiredSkill) break;
          crew.add(candidate);
          skill += candidate.skillRank(SocietySkill.construction);
        }
        final scale = granary.level;
        final materialsAvailable = quote.materialCost.entries.every((entry) =>
            (regionalStock.items[entry.key] ?? 0) >= entry.value * scale);
        if (crew.length >= quote.minimumLabor && skill >= requiredSkill &&
            (workforce == null || workforce.availableLabor >= crew.length) &&
            region.treasury >= quote.treasuryCost * scale && materialsAvailable) {
          final id = 'plan:${region.id}:upgrade:${granary.id}:${state.society.day}';
          proposals.add(WorldPlanProposal(
            id: id,
            rationale: '仓储压力持续偏高，建议升级现有粮仓而不是重复占用新地块',
            requiresApproval: true,
            intent: WorldIntent(
              id: id,
              type: WorldIntentType.upgradeBuilding,
              regionId: region.id,
              buildingId: granary.id,
              actorIds: crew.map((person) => person.id).toList(),
            ),
          ));
        }
      }
      if (availablePlot == null) continue;
      final disease = state.health.where((record) =>
          state.society.households.any((home) => home.id == record.householdId && home.regionId == region.id))
          .fold<int>(0, (sum, record) => sum + record.diseaseBurden);
      final count = state.health.where((record) =>
          state.society.households.any((home) => home.id == record.householdId && home.regionId == region.id)).length;
      final meanDisease = count == 0 ? 0 : disease ~/ count;
      SocietyBuildingType? suggested;
      String rationale = '';
      if (!regionalBuildings.any((building) => building.type == SocietyBuildingType.granary) &&
          (region.capacity - region.warehouse < population * 3 || strategicValue >= 85)) {
        suggested = SocietyBuildingType.granary;
        rationale = '仓储容量不足，粮食损耗与供给风险上升';
      } else if (!regionalBuildings.any((building) => building.type == SocietyBuildingType.workshop) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.granary)) {
        suggested = SocietyBuildingType.workshop;
        rationale = '需要工坊培养营造、工程和工艺人才';
      } else if (!regionalBuildings.any((building) => building.type == SocietyBuildingType.academy) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.workshop)) {
        suggested = SocietyBuildingType.academy;
        rationale = '需要学舍建立农学、治理、商贸与医理训练体系';
      } else if (meanDisease >= 40 &&
          !regionalBuildings.any((building) => building.type == SocietyBuildingType.infirmary) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.academy)) {
        suggested = SocietyBuildingType.infirmary;
        rationale = '人口疾病负担偏高，需要医疗与卫生设施';
      } else if (((population >= 20 && region.order >= 40) ||
              (strategicValue >= 85 && population >= 10 && region.order >= 35)) &&
          !regionalBuildings.any((building) => building.type == SocietyBuildingType.wall) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.workshop)) {
        suggested = SocietyBuildingType.wall;
        rationale = '人口与工程能力达到要求，可建设基础防御设施';
      } else if (population >= 20 && region.order >= 40 &&
          !regionalBuildings.any((building) => building.type == SocietyBuildingType.fortress) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.wall) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.academy)) {
        suggested = SocietyBuildingType.fortress;
        rationale = '人口和秩序达到要求，可升级为区域堡垒';
      } else if (population >= 50 && region.order >= 60 &&
          !regionalBuildings.any((building) => building.type == SocietyBuildingType.castle) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.fortress) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.academy)) {
        suggested = SocietyBuildingType.castle;
        rationale = '人口、治理和既有防御体系达到城堡建设条件';
      } else if (population >= 100 && region.order >= 70 &&
          !regionalBuildings.any((building) => building.type == SocietyBuildingType.city) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.fortress) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.castle) &&
          regionalBuildings.any((building) => building.type == SocietyBuildingType.academy)) {
        suggested = SocietyBuildingType.city;
        rationale = '人口、财政、治理与城防体系达到城池建设门槛';
      }
      if (suggested == null || state.projects.any((project) =>
          project.regionId == region.id && project.type == suggested)) {
        continue;
      }
      final quote = const SocietyConstructionEngine().quote(suggested);
      final stock = state.stocks.where((item) => item.regionId == region.id).firstOrNull;
      if (stock == null || availablePlot.area < quote.minimumLandArea) {
        continue;
      }
      final reservedWorkers = state.projects.where((project) =>
          !project.delegated && project.regionId == region.id)
          .expand((project) => project.workerIds).toSet();
      final candidates = state.society.people.where((person) =>
          person.regionId == region.id &&
          person.active &&
          person.energy >= 2 &&
          !reservedWorkers.contains(person.id)).toList()
        ..sort((a, b) {
          final aScore = quote.minimumSkills.keys.fold<int>(
            0, (sum, skill) => sum + a.skillRank(skill));
          final bScore = quote.minimumSkills.keys.fold<int>(
            0, (sum, skill) => sum + b.skillRank(skill));
          return bScore.compareTo(aScore);
        });
      final selectedCrew = <SocietyPerson>[];
      final remaining = <SocietySkill, int>{
        for (final entry in quote.minimumSkills.entries) entry.key: entry.value,
      };
      for (final candidate in candidates) {
        if (selectedCrew.length >= quote.minimumLabor &&
            remaining.values.every((value) => value == 0)) {
          break;
        }
        selectedCrew.add(candidate);
        for (final skill in remaining.keys.toList()) {
          remaining[skill] = ((remaining[skill] ?? 0) -
              candidate.skillRank(skill)).clamp(0, 100).toInt();
        }
      }
      final selfQualified = remaining.values.every((value) => value == 0) &&
          selectedCrew.length >= quote.minimumLabor &&
          (workforce == null || workforce.availableLabor >= selectedCrew.length) &&
          region.treasury >= quote.treasuryCost &&
          quote.materialCost.entries.every((entry) =>
              (stock.items[entry.key] ?? 0) >= entry.value);
      final reservedContractorLabor = state.projects.where((project) =>
          project.delegated && project.contractorId != null)
          .fold<Map<String, int>>({}, (totals, project) {
            final minimum = quoteForProject(project.type);
            totals[project.contractorId!] =
                (totals[project.contractorId!] ?? 0) + minimum;
            return totals;
          });
      final qualifiedContractor = allowDelegation
          ? state.contractors.where((item) =>
              item.regionId == region.id &&
              item.active &&
              item.availableLabor -
                  (reservedContractorLabor[item.id] ?? 0) >= quote.minimumLabor &&
              quote.minimumSkills.entries.every((entry) =>
                  (item.skills[entry.key.name] ?? 0) >= entry.value) &&
              region.treasury >= ((quote.treasuryCost * 2 * 30 + 99) ~/ 100)).firstOrNull
          : null;
      if (selfQualified) {
        final id = 'plan:${region.id}:${suggested.name}:${state.society.day}:self';
        proposals.add(WorldPlanProposal(
          id: id,
          rationale: '$rationale（自建）',
          requiresApproval: true,
          intent: WorldIntent(
            id: id,
            type: WorldIntentType.startConstruction,
            regionId: region.id,
            requesterId: requesterId,
            projectId: 'project:$id',
            parcelId: availablePlot.id,
            buildingType: suggested,
            actorIds: selectedCrew.map((person) => person.id).toList(),
          ),
        ));
      }
      if (qualifiedContractor != null) {
        final id = 'plan:${region.id}:${suggested.name}:${state.society.day}:delegate';
        proposals.add(WorldPlanProposal(
          id: id,
          rationale: '$rationale（委托：${qualifiedContractor.name}）',
          requiresApproval: true,
          intent: WorldIntent(
            id: id,
            type: WorldIntentType.startConstruction,
            regionId: region.id,
            requesterId: requesterId,
            projectId: 'project:$id',
            parcelId: availablePlot.id,
            buildingType: suggested,
            delegated: true,
            contractorId: qualifiedContractor.id,
            authorized: true,
          ),
        ));
      }
    }
    return List.unmodifiable(proposals);
  }

  WorldTransactionResult executeApproved({
    required IntegratedWorldState state,
    required String transactionId,
    required List<WorldPlanProposal> proposals,
    required Set<String> approvedPlanIds,
  }) {
    final approved = proposals.where((proposal) =>
        approvedPlanIds.contains(proposal.id)).toList();
    if (approved.length != approvedPlanIds.length) {
      throw StateError('批准列表包含不存在的规划编号');
    }
    if (approved.any((proposal) => !proposal.requiresApproval)) {
      throw StateError('自动规划授权状态无效');
    }
    final reservedPlots = <String>{};
    for (final proposal in approved) {
      final parcelId = proposal.intent.parcelId;
      if (parcelId != null && !reservedPlots.add(parcelId)) {
        throw StateError('同一地块不能同时批准多个建设方案，请在自建与委托方案中择一');
      }
    }
    return const WorldTransactionEngine().execute(
      initial: state,
      transactionId: transactionId,
      intents: approved.map((proposal) => proposal.intent).toList(),
      advanceDay: false,
    );
  }
}
