// ignore_for_file: prefer_interpolation_to_compose_strings, curly_braces_in_flow_control_structures

import 'dart:convert';

import 'valley_world_engine.dart';

enum SocietyRole { farmer, merchant, carrier, official }
enum SocietyAction { harvest, store, transport, trade, assessTax, relief, rest, migrate, splitHousehold, transferLand, trainSkill }
enum SocietySkill { agriculture, commerce, logistics, governance, medicine, anatomy, physiology, herbalism, acupuncture, publicHealth, construction, fortification, tactics, engineering, craftsmanship }
enum ValleySeason { spring, summer, autumn, winter }
enum ValleyWeather { clear, rain, drought, storm }

class SocietyPerson {
  const SocietyPerson({required this.id, required this.name, required this.role,
    this.skill = 1, this.energy = 10, this.experience = 0, this.level = 1,
    this.regionId = 'river', this.householdId, this.active = true, this.workload = 0,
    this.skills = const <String, int>{}});
  final String id, name, regionId;
  final String? householdId;
  final SocietyRole role;
  final int skill, energy, experience, level, workload;
  final bool active;
  final Map<String, int> skills;

  int get skillPointBudget => 3 + level * 2 + experience ~/ 5;
  int get allocatedSkillPoints => skills.values.fold<int>(0, (sum, rank) => sum + rank);
  int skillRank(SocietySkill skill) => skills[skill.name] ?? 0;

  SocietyPerson allocateSkills(Map<String, int> allocation) {
    for (final entry in allocation.entries) {
      if (!SocietySkill.values.any((item) => item.name == entry.key) ||
          entry.value < 0 || entry.value > 100) {
        throw StateError('技能类别或等级不合法：${entry.key}');
      }
    }
    final points = allocation.values.fold<int>(0, (sum, rank) => sum + rank);
    if (points > skillPointBudget) {
      throw StateError('技能点不足：已分配 $points，当前上限 $skillPointBudget');
    }
    return copyWith(skills: Map.unmodifiable(allocation));
  }

  SocietyPerson copyWith({int? skill, int? energy, int? experience, int? level,
    int? workload, String? regionId, String? householdId, Map<String, int>? skills}) =>
      SocietyPerson(id:id,name:name,role:role,regionId:regionId??this.regionId,householdId:householdId??this.householdId,active:active,
        skill:skill??this.skill,energy:energy??this.energy,
        experience:experience??this.experience,level:level??this.level,
        workload:workload??this.workload,skills:skills??this.skills);
  Map<String,Object?> toJson()=>{'id':id,'name':name,'role':role.name,
    'regionId':regionId,'householdId':householdId,'skill':skill,'energy':energy,'experience':experience,
    'level':level,'workload':workload,'active':active,'skills':skills};
  factory SocietyPerson.fromJson(Map<String,dynamic> j)=>SocietyPerson(
    id:j['id'] as String,name:j['name'] as String,
    role:SocietyRole.values.byName(j['role'] as String),
    regionId:j['regionId'] as String? ?? 'river',householdId:j['householdId'] as String?,skill:j['skill'] as int? ?? 1,
    energy:j['energy'] as int? ?? 10,experience:j['experience'] as int? ?? 0,
    level:j['level'] as int? ?? 1,workload:j['workload'] as int? ?? 0,
    active:j['active'] as bool? ?? true,
    skills:Map<String, int>.from(j['skills'] as Map? ?? const <String, int>{}));
}

class SocietyHousehold {
  const SocietyHousehold({required this.id,required this.regionId,
    this.population=5,this.grain=20,this.farmland=2,this.taxRate=10,
    this.lastHarvestDay=0,this.lastTaxDay=0,this.ownerId='household',this.ageYears=30,
    this.childCount=0,int? adultCount,this.elderCount=0,this.migrationTargetId,
    this.landQuality=50,int? cultivatedArea,this.hasLandRight=true})
      : adultCount = adultCount ?? (population > childCount + elderCount ? population - childCount - elderCount : 0),
        cultivatedArea = cultivatedArea ?? farmland;
  final String id, regionId;
  final int population, grain, farmland, cultivatedArea, landQuality, taxRate, lastHarvestDay, lastTaxDay, ageYears, childCount, adultCount, elderCount;
  final bool hasLandRight;
  final String ownerId;
  final String? migrationTargetId;
  SocietyHousehold copyWith({int? population,int? grain,int? lastHarvestDay,int? lastTaxDay,String? regionId,String? ownerId,int? farmland,int? cultivatedArea,int? landQuality,bool? hasLandRight,int? ageYears,int? childCount,int? adultCount,int? elderCount})=>
    SocietyHousehold(id:id,regionId:regionId??this.regionId,population:population??this.population,
      grain:grain??this.grain,farmland:farmland??this.farmland,cultivatedArea:cultivatedArea??this.cultivatedArea,
      landQuality:landQuality??this.landQuality,hasLandRight:hasLandRight??this.hasLandRight,taxRate:taxRate,
      lastHarvestDay:lastHarvestDay??this.lastHarvestDay,lastTaxDay:lastTaxDay??this.lastTaxDay,ownerId:ownerId??this.ownerId,ageYears:ageYears??this.ageYears,childCount:childCount??this.childCount,adultCount:adultCount??this.adultCount,elderCount:elderCount??this.elderCount,migrationTargetId:migrationTargetId);
  Map<String,Object?> toJson()=>{'id':id,'regionId':regionId,'population':population,
    'grain':grain,'farmland':farmland,'cultivatedArea':cultivatedArea,'landQuality':landQuality,'hasLandRight':hasLandRight,
    'taxRate':taxRate,'lastHarvestDay':lastHarvestDay,'lastTaxDay':lastTaxDay,'ownerId':ownerId,'ageYears':ageYears,'childCount':childCount,'adultCount':adultCount,'elderCount':elderCount,'migrationTargetId':migrationTargetId};
  factory SocietyHousehold.fromJson(Map<String,dynamic> j)=>SocietyHousehold(
    id:j['id'] as String,regionId:j['regionId'] as String,
    population:j['population'] as int? ?? 5,grain:j['grain'] as int? ?? 20,
    farmland:j['farmland'] as int? ?? 2,cultivatedArea:j['cultivatedArea'] as int?,
    landQuality:j['landQuality'] as int? ?? 50,hasLandRight:j['hasLandRight'] as bool? ?? true,
    taxRate:j['taxRate'] as int? ?? 10,
    lastHarvestDay:j['lastHarvestDay'] as int? ?? 0,lastTaxDay:j['lastTaxDay'] as int? ?? 0,ownerId:j['ownerId'] as String? ?? 'household',ageYears:j['ageYears'] as int? ?? 30,childCount:j['childCount'] as int? ?? 0,adultCount:j['adultCount'] as int? ?? ((j['population'] as int? ?? 5) - (j['childCount'] as int? ?? 0) - (j['elderCount'] as int? ?? 0)),elderCount:j['elderCount'] as int? ?? 0,migrationTargetId:j['migrationTargetId'] as String?);
}

class SocietyRegion {
  const SocietyRegion({required this.id,required this.name,this.warehouse=100,
    this.capacity=200,this.market=0,this.fieldGrain=0,this.basePrice=10,this.price=10,
    this.transportCost=2,this.treasury=100,this.order=60,this.demandBonus=0,this.competition=1,
    this.storageProtection=0,this.constructionDemand=0});
  final String id,name;
  final int warehouse,capacity,market,fieldGrain,basePrice,price,transportCost,treasury,order,demandBonus,competition,storageProtection,constructionDemand;
  SocietyRegion copyWith({int? warehouse,int? capacity,int? market,int? fieldGrain,int? price,int? treasury,int? order,int? demandBonus,int? competition,int? storageProtection,int? constructionDemand})=>
    SocietyRegion(id:id,name:name,warehouse:warehouse??this.warehouse,
      capacity:capacity??this.capacity,market:market??this.market,fieldGrain:fieldGrain??this.fieldGrain,basePrice:basePrice,
      price:price??this.price,transportCost:transportCost,treasury:treasury??this.treasury,order:order??this.order,demandBonus:demandBonus??this.demandBonus,competition:competition??this.competition,
      storageProtection:storageProtection??this.storageProtection,constructionDemand:constructionDemand??this.constructionDemand);
  Map<String,Object?> toJson()=>{'id':id,'name':name,'warehouse':warehouse,
    'capacity':capacity,'market':market,'fieldGrain':fieldGrain,'basePrice':basePrice,'price':price,
    'transportCost':transportCost,'treasury':treasury,'order':order,'demandBonus':demandBonus,'competition':competition,
     'storageProtection':storageProtection,'constructionDemand':constructionDemand};
  factory SocietyRegion.fromJson(Map<String,dynamic> j)=>SocietyRegion(
    id:j['id'] as String,name:j['name'] as String,
    warehouse:j['warehouse'] as int? ?? 100,capacity:j['capacity'] as int? ?? 200,
    market:j['market'] as int? ?? 0,fieldGrain:j['fieldGrain'] as int? ?? 0,basePrice:j['basePrice'] as int? ?? 10,
    price:j['price'] as int? ?? 10,transportCost:j['transportCost'] as int? ?? 2,
    treasury:j['treasury'] as int? ?? 100,order:j['order'] as int? ?? 60,demandBonus:j['demandBonus'] as int? ?? 0,competition:j['competition'] as int? ?? 1,
     storageProtection:j['storageProtection'] as int? ?? 0,constructionDemand:j['constructionDemand'] as int? ?? 0);
}

class SocietyTask {
  const SocietyTask({required this.id,required this.action,required this.actorIds,
    required this.regionId,this.householdId,this.targetRegionId,this.amount=1,
    this.priority=0,this.dependsOn=const [],this.skillTag,this.trainingSkill,
    this.routeCost=0,this.routeToll=0,this.routeDanger=0,this.travelDays=0});
  final String id,regionId;
  final SocietyAction action;
  final List<String> actorIds;
  final String? householdId,targetRegionId;
  final int amount,priority,routeCost,routeToll,routeDanger,travelDays;
  final List<String> dependsOn;
  final SocietyRole? skillTag;
  final SocietySkill? trainingSkill;
  SocietyTask copyWith({int? routeCost,int? routeToll,int? routeDanger,int? travelDays}) => SocietyTask(
    id:id,action:action,actorIds:actorIds,regionId:regionId,householdId:householdId,
    targetRegionId:targetRegionId,amount:amount,priority:priority,dependsOn:dependsOn,
    skillTag:skillTag,trainingSkill:trainingSkill,
    routeCost:routeCost??this.routeCost,routeToll:routeToll??this.routeToll,
    routeDanger:routeDanger??this.routeDanger,travelDays:travelDays??this.travelDays);
  Map<String,Object?> toJson()=>{'id':id,'action':action.name,'actorIds':actorIds,
    'regionId':regionId,'householdId':householdId,'targetRegionId':targetRegionId,
    'amount':amount,'priority':priority,'dependsOn':dependsOn,
    'skillTag':skillTag?.name,'trainingSkill':trainingSkill?.name,
    'routeCost':routeCost,'routeToll':routeToll,'routeDanger':routeDanger,'travelDays':travelDays};
  factory SocietyTask.fromJson(Map<String,dynamic> j)=>SocietyTask(
    id:j['id'] as String,action:SocietyAction.values.byName(j['action'] as String),
    actorIds:(j['actorIds'] as List).cast<String>(),regionId:j['regionId'] as String,
    householdId:j['householdId'] as String?,targetRegionId:j['targetRegionId'] as String?,
    amount:j['amount'] as int? ?? 1,priority:j['priority'] as int? ?? 0,
    dependsOn:(j['dependsOn'] as List? ?? const []).cast<String>(),
    skillTag:j['skillTag']==null?null:SocietyRole.values.byName(j['skillTag'] as String),
    trainingSkill:j['trainingSkill']==null?null:SocietySkill.values.byName(j['trainingSkill'] as String),
    routeCost:j['routeCost'] as int? ?? j['routeDistance'] as int? ?? 0,routeToll:j['routeToll'] as int? ?? 0,
    routeDanger:j['routeDanger'] as int? ?? 0,travelDays:j['travelDays'] as int? ?? 0);
}

class SocietyWorldState {
  const SocietyWorldState({this.day=1,this.people=const [],this.households=const [],
    this.regions=const [],this.tasks=const [],this.completedTaskIds=const [],this.weatherSeed=17,this.taxCost=2,this.version=1,this.couplingVersion=0});
  final int day,weatherSeed,taxCost,version,couplingVersion;
  final List<SocietyPerson> people;
  final List<SocietyHousehold> households;
  final List<SocietyRegion> regions;
  final List<SocietyTask> tasks;
  final List<String> completedTaskIds;
  ValleySeason get season=>ValleySeason.values[((day-1)~/90)%4];
  ValleyWeather get weather {
    final n=(weatherSeed+day*17)%20;
    if(n<2)return ValleyWeather.drought;
    if(n<5)return ValleyWeather.storm;
    if(n<10)return ValleyWeather.rain;
    return ValleyWeather.clear;
  }
  Map<String,Object?> toJson()=>{'day':day,'people':people.map((x)=>x.toJson()).toList(),
    'households':households.map((x)=>x.toJson()).toList(),
    'regions':regions.map((x)=>x.toJson()).toList(),
    'tasks':tasks.map((x)=>x.toJson()).toList(),'completedTaskIds':completedTaskIds,'weatherSeed':weatherSeed,
    'taxCost':taxCost,'version':version,'couplingVersion':couplingVersion};
  factory SocietyWorldState.fromJson(Map<String,dynamic> j)=>SocietyWorldState(
    day:j['day'] as int? ?? 1,
    people:(j['people'] as List? ?? const []).map((x)=>SocietyPerson.fromJson(x as Map<String,dynamic>)).toList(),
    households:(j['households'] as List? ?? const []).map((x)=>SocietyHousehold.fromJson(x as Map<String,dynamic>)).toList(),
    regions:(j['regions'] as List? ?? const []).map((x)=>SocietyRegion.fromJson(x as Map<String,dynamic>)).toList(),
    tasks:(j['tasks'] as List? ?? const []).map((x)=>SocietyTask.fromJson(x as Map<String,dynamic>)).toList(),
    completedTaskIds:(j['completedTaskIds'] as List? ?? const []).cast<String>(),
    weatherSeed:j['weatherSeed'] as int? ?? 17,taxCost:j['taxCost'] as int? ?? 2,
    version:j['version'] as int? ?? 1,couplingVersion:j['couplingVersion'] as int? ?? 0);
}


class SocietyTaskPlanner {
  const SocietyTaskPlanner();

  SocietyTask? assign({
    required SocietyWorldState state,
    required String taskId,
    required SocietyAction action,
    required String regionId,
    required Map<SocietyRole, int> crew,
    String? householdId,
    String? targetRegionId,
    int amount = 1,
  }) {
    final selected = <String>[];
    for (final requirement in crew.entries) {
      if (requirement.value <= 0) return null;
      final candidates = state.people
          .where((person) => person.active &&
              person.energy > 0 &&
              person.role == requirement.key &&
              person.regionId == regionId &&
              !selected.contains(person.id))
          .toList()
        ..sort((a, b) {
          final energy = b.energy.compareTo(a.energy);
          if (energy != 0) return energy;
          final skill = b.skill.compareTo(a.skill);
          return skill != 0 ? skill : a.id.compareTo(b.id);
        });
      if (candidates.length < requirement.value) return null;
      selected.addAll(candidates.take(requirement.value).map((p) => p.id));
    }
    if (selected.isEmpty) return null;
    return SocietyTask(
      id: taskId,
      action: action,
      actorIds: List.unmodifiable(selected),
      regionId: regionId,
      householdId: householdId,
      targetRegionId: targetRegionId,
      amount: amount,
    );
  }
}

class SocietySettlement {
  const SocietySettlement(this.state,this.summaries);
  final SocietyWorldState state;
  final List<String> summaries;
}

/// Keeps the legacy single-region valley view and the richer regional
/// society model coupled. SocietyRegion is authoritative for shared regional
/// stocks; household cohorts are authoritative for population and farmland.
class SocietyValleyCoupler {
  const SocietyValleyCoupler();

  static const primaryRegionId = 'river';
  static const currentCouplingVersion = 1;

  SocietyWorldState markCoupled(SocietyWorldState society) {
    if (society.couplingVersion >= currentCouplingVersion) return society;
    return SocietyWorldState(
      day: society.day,
      people: society.people,
      households: society.households,
      regions: society.regions,
      tasks: society.tasks,
      completedTaskIds: society.completedTaskIds,
      weatherSeed: society.weatherSeed,
      taxCost: society.taxCost,
      version: society.version,
      couplingVersion: currentCouplingVersion,
    );
  }

  /// One-time consolidation for saves created before the two economy models
  /// shared a ledger. The old region and valley stocks were independently
  /// persisted, so inventories, capacity and treasury are added rather than
  /// silently discarding either side.
  SocietyWorldState migrateLegacyState(
    SocietyWorldState society,
    ValleyWorldState valley,
  ) {
    if (society.couplingVersion >= currentCouplingVersion) return society;
    final regionIndex = society.regions.indexWhere(
      (region) => region.id == primaryRegionId,
    );
    if (regionIndex < 0) {
      throw StateError('旧存档缺少河谷主地区，无法安全迁移');
    }
    final oldRegion = society.regions[regionIndex];
    final households = society.households.toList(growable: true);
    final localIndices = <int>[];
    for (var i = 0; i < households.length; i++) {
      if (households[i].regionId == primaryRegionId) localIndices.add(i);
    }
    if (localIndices.isEmpty && (valley.population > 0 || valley.farmland > 0)) {
      households.add(SocietyHousehold(
        id: 'legacy-valley-household',
        regionId: primaryRegionId,
        population: valley.population,
        grain: 0,
        farmland: valley.farmland,
        lastHarvestDay: valley.lastHarvestDay,
        lastTaxDay: valley.lastTaxDay,
        ownerId: 'legacy-migration',
      ));
      localIndices.add(households.length - 1);
    } else if (localIndices.isNotEmpty) {
      final currentPopulation = localIndices.fold<int>(
        0,
        (sum, index) => sum + households[index].population,
      );
      final currentFarmland = localIndices.fold<int>(
        0,
        (sum, index) => sum + households[index].farmland,
      );
      final populationGap = valley.population > currentPopulation
          ? valley.population - currentPopulation
          : 0;
      final farmlandGap = valley.farmland > currentFarmland
          ? valley.farmland - currentFarmland
          : 0;
      var largestIndex = localIndices.first;
      for (final index in localIndices.skip(1)) {
        if (households[index].population > households[largestIndex].population) {
          largestIndex = index;
        }
      }
      final largest = households[largestIndex];
      households[largestIndex] = largest.copyWith(
        population: largest.population + populationGap,
        adultCount: largest.adultCount + populationGap,
        farmland: largest.farmland + farmlandGap,
        lastHarvestDay: largest.lastHarvestDay > valley.lastHarvestDay
            ? largest.lastHarvestDay
            : valley.lastHarvestDay,
        lastTaxDay: largest.lastTaxDay > valley.lastTaxDay
            ? largest.lastTaxDay
            : valley.lastTaxDay,
      );
      for (final index in localIndices) {
        if (index == largestIndex) continue;
        final household = households[index];
        households[index] = household.copyWith(
          lastHarvestDay: household.lastHarvestDay > valley.lastHarvestDay
              ? household.lastHarvestDay
              : valley.lastHarvestDay,
          lastTaxDay: household.lastTaxDay > valley.lastTaxDay
              ? household.lastTaxDay
              : valley.lastTaxDay,
        );
      }
    }

    final totalMarket = oldRegion.market + valley.marketGrain;
    final mergedPrice = totalMarket > 0
        ? (oldRegion.price * oldRegion.market +
                valley.grainPrice * valley.marketGrain) ~/
            totalMarket
        : (oldRegion.price + valley.grainPrice) ~/ 2;
    final regions = society.regions.toList(growable: true);
    regions[regionIndex] = oldRegion.copyWith(
      warehouse: oldRegion.warehouse + valley.grain,
      capacity: oldRegion.capacity + valley.granaryCapacity,
      market: totalMarket,
      fieldGrain: oldRegion.fieldGrain + valley.fieldGrain,
      price: mergedPrice < 1 ? 1 : mergedPrice,
      treasury: oldRegion.treasury + valley.treasury,
      order: valley.order,
    );
    return SocietyWorldState(
      day: society.day,
      people: society.people,
      households: List.unmodifiable(households),
      regions: List.unmodifiable(regions),
      tasks: society.tasks,
      completedTaskIds: society.completedTaskIds,
      weatherSeed: society.weatherSeed,
      taxCost: society.taxCost,
      version: society.version,
      couplingVersion: currentCouplingVersion,
    );
  }

  ValleyWorldState projectSocietyToValley(
    ValleyWorldState valley,
    SocietyWorldState society,
  ) {
    final region = society.regions.where((item) => item.id == primaryRegionId);
    if (region.isEmpty) {
      throw StateError('社会模拟缺少主地区，拒绝生成脱节的河谷状态');
    }
    final primary = region.first;
    final households = society.households
        .where((household) => household.regionId == primaryRegionId);
    final population = households.fold<int>(0, (sum, item) => sum + item.population);
    final farmland = households.fold<int>(0, (sum, item) => sum + item.farmland);
    final lastHarvestDay = households.fold<int>(0, (day, item) =>
        item.lastHarvestDay > day ? item.lastHarvestDay : day);
    final lastTaxDay = households.fold<int>(0, (day, item) =>
        item.lastTaxDay > day ? item.lastTaxDay : day);
    return valley.copyWith(
      grain: primary.warehouse,
      fieldGrain: primary.fieldGrain,
      marketGrain: primary.market,
      treasury: primary.treasury,
      granaryCapacity: primary.capacity,
      grainPrice: primary.price,
      order: primary.order,
      population: population,
      farmland: farmland,
      lastHarvestDay: lastHarvestDay > valley.lastHarvestDay ? lastHarvestDay : valley.lastHarvestDay,
      lastTaxDay: lastTaxDay > valley.lastTaxDay ? lastTaxDay : valley.lastTaxDay,
    );
  }

  SocietyWorldState applyValleyToSociety(
    SocietyWorldState society,
    ValleyWorldState valley, {
    required ValleyActionType action,
  }) {
    final primary = society.regions.where((region) => region.id == primaryRegionId);
    if (primary.isEmpty) {
      throw StateError('社会模拟缺少主地区，无法接收河谷行动结果');
    }
    final previous = primary.first;
    var households = society.households;
    if (action == ValleyActionType.harvest) {
      households = households.map((household) =>
          household.regionId == primaryRegionId
              ? household.copyWith(lastHarvestDay: valley.lastHarvestDay)
              : household).toList(growable: false);
    } else if (action == ValleyActionType.collectTax) {
      final collected = valley.grain - previous.warehouse;
      if (collected > 0) {
        households = _transferHouseholdGrain(households, collected, remove: true);
      }
      households = households.map((household) =>
          household.regionId == primaryRegionId
              ? household.copyWith(lastTaxDay: valley.lastTaxDay)
              : household).toList(growable: false);
    } else if (action == ValleyActionType.relief) {
      final issued = previous.warehouse - valley.grain;
      if (issued > 0) {
        households = _transferHouseholdGrain(households, issued, remove: false);
      }
    }
    final regions = society.regions.map((region) {
      if (region.id != primaryRegionId) return region;
      return region.copyWith(
        warehouse: valley.grain,
        fieldGrain: valley.fieldGrain,
        capacity: valley.granaryCapacity,
        market: valley.marketGrain,
        price: valley.grainPrice,
        treasury: valley.treasury,
        order: valley.order,
      );
    }).toList(growable: false);
    return SocietyWorldState(
      day: society.day,
      people: society.people,
      households: households,
      regions: regions,
      tasks: society.tasks,
      completedTaskIds: society.completedTaskIds,
      weatherSeed: society.weatherSeed,
      taxCost: society.taxCost,
      version: society.version,
      couplingVersion: society.couplingVersion,
    );
  }

  List<SocietyHousehold> _transferHouseholdGrain(
    List<SocietyHousehold> households,
    int amount, {
    required bool remove,
  }) {
    final selected = households
        .where((household) => household.regionId == primaryRegionId)
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final totalPopulation = selected.fold<int>(0, (sum, item) => sum + item.population);
    if (amount <= 0 || totalPopulation <= 0) {
      throw StateError('家庭粮食转移缺少有效数量或人口');
    }
    if (remove && selected.fold<int>(0, (sum, item) => sum + item.grain) < amount) {
      throw StateError('家庭存粮不足，不能完成河谷税粮征收');
    }
    var remaining = amount;
    final changes = <String, int>{};
    for (var index = 0; index < selected.length; index++) {
      final household = selected[index];
      final planned = index == selected.length - 1
          ? remaining
          : amount * household.population ~/ totalPopulation;
      final moved = remove
          ? (planned < household.grain ? planned : household.grain)
          : planned;
      changes[household.id] = moved;
      remaining -= moved;
    }
    if (remove && remaining > 0) {
      for (final household in selected) {
        final already = changes[household.id] ?? 0;
        final available = household.grain - already;
        final extra = remaining < available ? remaining : available;
        changes[household.id] = already + extra;
        remaining -= extra;
        if (remaining == 0) break;
      }
    }
    if (remaining != 0) {
      throw StateError('家庭粮食分配未能守恒，世界事务已取消');
    }
    return households.map((household) {
      final moved = changes[household.id];
      if (moved == null) return household;
      return household.copyWith(grain: remove ? household.grain - moved : household.grain + moved);
    }).toList(growable: false);
  }
}

class SocietyTaskGraph {
  const SocietyTaskGraph();

  void validate(SocietyWorldState state) {
    for (final person in state.people) {
      final allocated = person.skills.values.fold<int>(0, (sum, rank) => sum + rank);
      for (final entry in person.skills.entries) {
        if (!SocietySkill.values.any((skill) => skill.name == entry.key) ||
            entry.value < 0 || entry.value > 100) {
          throw StateError('人物技能配置无效：${person.id}/${entry.key}');
        }
      }
      if (allocated > person.skillPointBudget) {
        throw StateError('人物技能点超出成长上限：${person.id}');
      }
    }
    final byId = <String, SocietyTask>{};
    for (final task in state.tasks) {
      if (byId.containsKey(task.id)) {
        throw StateError('任务编号重复：' + task.id);
      }
      byId[task.id] = task;
    }
    final completed = state.completedTaskIds.toSet();
    for (final task in state.tasks) {
      for (final dependency in task.dependsOn) {
        if (dependency == task.id) {
          throw StateError('任务不能依赖自身：' + task.id);
        }
        if (!completed.contains(dependency) && !byId.containsKey(dependency)) {
          throw StateError('任务前置条件不存在：' + dependency);
        }
      }
    }

    final visiting = <String>{};
    final visited = <String>{};
    void visit(String id) {
      if (visited.contains(id) || completed.contains(id)) return;
      if (!visiting.add(id)) {
        throw StateError('任务依赖存在循环：' + id);
      }
      final task = byId[id];
      if (task != null) {
        for (final dependency in task.dependsOn) {
          if (byId.containsKey(dependency) && !completed.contains(dependency)) {
            visit(dependency);
          }
        }
      }
      visiting.remove(id);
      visited.add(id);
    }

    for (final id in byId.keys) {
      visit(id);
    }
  }

  bool isReady(SocietyTask task, Set<String> completedTaskIds) =>
      task.dependsOn.every(completedTaskIds.contains);
}

class SocietySimulationEngine {
  const SocietySimulationEngine();

  List<int> _cohortsAfterDeaths({
    required int deaths,
    required int children,
    required int adults,
    required int elders,
  }) {
    final counts = [children, adults, elders];
    final total = counts.fold<int>(0, (sum, count) => sum + count);
    if (deaths <= 0 || total <= 0) return counts;
    if (deaths > total) throw StateError('人口死亡数量超过现有人口');
    final removed = counts.map((count) => deaths * count ~/ total).toList();
    var remaining = deaths - removed.fold<int>(0, (sum, count) => sum + count);
    for (var index = 0; index < counts.length && remaining > 0; index++) {
      final available = counts[index] - removed[index];
      final extra = remaining < available ? remaining : available;
      removed[index] += extra;
      remaining -= extra;
    }
    if (remaining != 0) throw StateError('年龄组死亡分配不守恒');
    return [
      children - removed[0],
      adults - removed[1],
      elders - removed[2],
    ];
  }

  SocietySettlement settleDay(SocietyWorldState state) {
    const SocietyTaskGraph().validate(state);
    final people={for(final p in state.people)p.id:p};
    final homes={for(final h in state.households)h.id:h};
    final regions={for(final r in state.regions)r.id:r};
    final notes=<String>[];
    final deferred=<SocietyTask>[];
    final completed=<String>{...state.completedTaskIds};
    final tasks=[...state.tasks]..sort((a,b){final p=b.priority.compareTo(a.priority);return p!=0?p:a.id.compareTo(b.id);});
    for(final task in tasks) {
      if (!const SocietyTaskGraph().isReady(task, completed)) {
        notes.add(task.id + ':前置任务未完成，任务延期');
        deferred.add(task);
        continue;
      }
      final actors=task.actorIds.map((id)=>people[id]).toList();
      if(actors.isEmpty||actors.any((p)=>p==null||!p.active||p.energy<1)) {
        notes.add(task.id+':行动者不可用，任务延期'); deferred.add(task); continue;
      }
      final crew=actors.cast<SocietyPerson>();
      final roles=crew.map((p)=>p.role).toSet();
      final home=task.householdId==null?null:homes[task.householdId];
      final region=regions[task.regionId];
      if(region==null){notes.add(task.id+':地区不存在');deferred.add(task);continue;}
      var ok=false;
      var note='';
      switch(task.action) {
        case SocietyAction.harvest:
          if(home==null||!roles.contains(SocietyRole.farmer)||!home.hasLandRight||home.cultivatedArea<=0||(home.lastHarvestDay>0&&state.day-home.lastHarvestDay<90)) {
            note='缺少农户/家庭或本季已收获';break;
          }
          final skill=crew.where((p)=>p.role==SocietyRole.farmer).fold<int>(0,(sum,p)=>sum+p.skill+p.skillRank(SocietySkill.agriculture));
          final weather=state.weather==ValleyWeather.drought?1:
            state.weather==ValleyWeather.storm?2:state.weather==ValleyWeather.rain?4:5;
          final season=state.season==ValleySeason.winter?1:2;
          final yield=home.cultivatedArea*(weather+skill)*season*home.landQuality~/50;
          homes[home.id]=home.copyWith(grain:home.grain+yield,lastHarvestDay:state.day);
          note=home.id+'收获 '+yield.toString()+' 石';ok=true;break;
        case SocietyAction.store:
          if(home==null||!roles.contains(SocietyRole.farmer)){note='入仓需要农户与家庭';break;}
          final moved=home.grain<region.capacity-region.warehouse?home.grain:region.capacity-region.warehouse;
          if(moved<=0){note='仓容不足或家庭无余粮';break;}
          homes[home.id]=home.copyWith(grain:home.grain-moved);
          regions[region.id]=region.copyWith(warehouse:region.warehouse+moved);
          note='家庭入仓 '+moved.toString()+' 石';ok=true;break;
        case SocietyAction.transport:
          if (task.travelDays > 1) {
            deferred.add(task.copyWith(travelDays: task.travelDays - 1));
            notes.add(task.id + ':运输途中，剩余' + (task.travelDays - 1).toString() + '日');
            continue;
          }
          if(!roles.contains(SocietyRole.carrier)||task.targetRegionId==null||task.routeCost<=0){note='运输需运输队、有效目的地与地图路线';break;}
          final target=regions[task.targetRegionId];
          if(target==null||target.id==region.id){note='目的地无效';break;}
          final moved=region.warehouse<task.amount?region.warehouse:task.amount;
          final logisticsSkill=crew.fold<int>(0,(sum,p)=>sum+p.skillRank(SocietySkill.logistics));
          final unitCost=(region.transportCost-logisticsSkill~/10).clamp(1,region.transportCost).toInt();
          final cost=moved*unitCost*task.routeCost+task.routeToll;
          final routeLoss=(moved*task.routeDanger.clamp(0,100)~/100).clamp(0,moved).toInt();
          final delivered=moved-routeLoss;
          if(moved<=0||region.treasury<cost||target.capacity-target.warehouse<delivered){note='库存、运费或目的仓容不足';break;}
          regions[region.id]=region.copyWith(warehouse:region.warehouse-moved,treasury:region.treasury-cost);
          regions[target.id]=target.copyWith(market:target.market+delivered);
          note='运输 '+moved.toString()+' 石至 '+target.name+'，途中损耗 '+routeLoss.toString()+' 石';ok=true;break;
        case SocietyAction.trade:
          if(!roles.contains(SocietyRole.merchant)){note='贸易需商人';break;}
          final sold=region.market<task.amount?region.market:task.amount;
          if(sold<=0){note='市场无可售粮食';break;}
          final merchantSkill=crew.where((p)=>p.role==SocietyRole.merchant).fold<int>(0,(v,p)=>v+(p.skill+p.skillRank(SocietySkill.commerce))*2);
          final competitorCount=people.values.where((p)=>p.active&&p.role==SocietyRole.merchant&&p.regionId==region.id).length;
          final competitionDiscount=((competitorCount-1).clamp(0,10))*5;
          final unitPrice=(region.price*(100+merchantSkill-competitionDiscount)~/100).clamp(1,999);
          final income=sold*unitPrice;
          final pricePressure=(sold*region.competition).clamp(0,region.price);
          regions[region.id]=region.copyWith(market:region.market-sold,
            treasury:region.treasury+income,price:(region.price-pricePressure~/10).clamp(1,999).toInt());
          note='售粮 '+sold.toString()+' 石，收入 '+income.toString()+' 两';ok=true;break;
        case SocietyAction.assessTax:
          if(!roles.contains(SocietyRole.official)||home==null||(home.lastTaxDay>0&&state.day-home.lastTaxDay<90)){note='征税需官吏、土地税册且未在本期征收';break;}
          final gross=home.farmland*home.taxRate~/10;
          final governanceSkill=crew.fold<int>(0,(sum,p)=>sum+p.skillRank(SocietySkill.governance));
          final cost=(state.taxCost+gross~/5-governanceSkill~/10).clamp(1,state.taxCost+gross~/5);
          final net=gross>cost?gross-cost:0;
          if(gross<=0||home.grain<gross||region.capacity-region.warehouse<net||region.treasury<cost){note='税册、纳税能力或仓容不足';break;}
          homes[home.id]=home.copyWith(grain:home.grain-gross,lastTaxDay:state.day);
          regions[region.id]=region.copyWith(warehouse:region.warehouse+net,treasury:region.treasury-cost,order:(region.order-1).clamp(0,100).toInt());
          note='核征 '+gross.toString()+' 石，执行成本 '+cost.toString()+'，净入仓 '+net.toString();ok=true;break;
        case SocietyAction.relief:
          if(!roles.contains(SocietyRole.official)||home==null){note='赈济需官吏与家庭';break;}
          final affordable=region.treasury~/2;
          final issued=[region.warehouse,home.population,affordable].reduce((a,b)=>a<b?a:b);
          if(issued<=0){note='仓廪粮食或赈济财政不足';break;}
          homes[home.id]=home.copyWith(grain:home.grain+issued);
          regions[region.id]=region.copyWith(warehouse:region.warehouse-issued,treasury:region.treasury-issued*2,order:(region.order+issued).clamp(0,100).toInt());
          note='发放赈粮 '+issued.toString()+' 石';ok=true;break;
        case SocietyAction.trainSkill:
          if (task.trainingSkill == null || crew.length < 2) {
            note = '技能训练需要明确训练科目、导师与学员';
            break;
          }
          final ranked = [...crew]..sort((a, b) =>
              b.skillRank(task.trainingSkill!).compareTo(a.skillRank(task.trainingSkill!)));
          final mentor = ranked.first;
          final learner = ranked.last;
          final skill = task.trainingSkill!;
          final currentRank = learner.skillRank(skill);
          final usedPoints = learner.allocatedSkillPoints;
          if (mentor.id == learner.id ||
              mentor.skillRank(skill) < currentRank + 2 ||
              currentRank >= 100 ||
              usedPoints >= learner.skillPointBudget ||
              mentor.energy < 2 || learner.energy < 2 ||
              region.treasury < 5) {
            note = '导师水平、学员技能点、精力或训练经费不足';
            break;
          }
          final learnerSkills = Map<String, int>.from(learner.skills)
            ..[skill.name] = currentRank + 1;
          people[learner.id] = learner.copyWith(
            skills: Map.unmodifiable(learnerSkills),
          );
          regions[region.id] = region.copyWith(treasury: region.treasury - 5);
          note = '${learner.name}在${mentor.name}指导下提升${skill.name}技能';
          ok = true;
          break;
        case SocietyAction.rest:
          note='参与者休整';ok=true;break;
        case SocietyAction.migrate:
          if(home==null||task.targetRegionId==null||!regions.containsKey(task.targetRegionId)||task.targetRegionId==region.id||task.routeCost<=0){note='迁徙目标地区或地图路线无效';break;}
          final destination = regions[task.targetRegionId]!;
          final householdTravelCost = home.population * ((task.routeCost + 9) ~/ 10);
          final publicTravelCost = task.routeToll + task.routeCost;
          if (home.grain < householdTravelCost || region.treasury < publicTravelCost) {
            note='家庭迁徙口粮或公共道路费用不足';break;
          }
          final members = people.values.where((person) =>
              person.householdId == home.id && person.regionId == home.regionId).toList();
          homes[home.id]=home.copyWith(
            regionId:task.targetRegionId,
            grain:home.grain-householdTravelCost,
          );
          for (final member in members) {
            people[member.id] = member.copyWith(regionId: task.targetRegionId);
          }
          regions[region.id]=region.copyWith(
            treasury:region.treasury-publicTravelCost,
            order:(region.order-1).clamp(0,100).toInt(),
          );
          regions[destination.id]=destination.copyWith(
            order:(destination.order+1).clamp(0,100).toInt(),
          );
          note='${home.id}携${members.length}名登记家庭成员迁往${task.targetRegionId}；消耗迁徙口粮$householdTravelCost，原地土地权属保留';ok=true;break;
        case SocietyAction.splitHousehold:
          if(home==null||task.amount<=0||task.amount>=home.population||homes.containsKey(task.id)){note='家庭分化人数或新家庭编号无效';break;}
          final childShare=home.childCount*task.amount~/home.population;
          final elderShare=home.elderCount*task.amount~/home.population;
          final adultShare=task.amount-childShare-elderShare;
          homes[home.id]=home.copyWith(population:home.population-task.amount,grain:home.grain-(home.grain*task.amount~/home.population),childCount:home.childCount-childShare,adultCount:home.adultCount-adultShare,elderCount:home.elderCount-elderShare);
          homes[task.id]=SocietyHousehold(id:task.id,regionId:home.regionId,population:task.amount,grain:home.grain*task.amount~/home.population,farmland:0,taxRate:home.taxRate,lastHarvestDay:home.lastHarvestDay,lastTaxDay:home.lastTaxDay,ownerId:home.ownerId,ageYears:home.ageYears,childCount:childShare,adultCount:adultShare,elderCount:elderShare);
          note=home.id+'分化出新家庭 '+task.id;ok=true;break;
        case SocietyAction.transferLand:
          if(home==null||task.targetRegionId==null||task.amount<=0||task.amount>home.farmland){note='土地转让面积或受让人无效';break;}
          final recipient=homes[task.targetRegionId];
          if(recipient==null){note='受让家庭不存在';break;}
          homes[home.id]=home.copyWith(farmland:home.farmland-task.amount);
          homes[recipient.id]=recipient.copyWith(farmland:recipient.farmland+task.amount);
          note='${home.id}向 ${recipient.id} 转让 ${task.amount} 亩';ok=true;break;
      }
      if(ok) { completed.add(task.id); }
      if(ok) for(final actor in crew) {
        final current = people[actor.id] ?? actor;
        final exp=current.experience+1;
        final level=1+exp~/10;
        final energyCost = task.action == SocietyAction.rest ? 0 :
            (task.action == SocietyAction.trainSkill ? 2 : 1);
        people[actor.id]=current.copyWith(energy:task.action==SocietyAction.rest?
          (current.energy+5).clamp(0,10).toInt():current.energy-energyCost,
          experience:exp,level:level,workload:current.workload+1,
          skill:level>current.level&&current.skill<10?current.skill+1:current.skill);
      }
      if(!ok) deferred.add(task);
      notes.add(task.id+':'+note);
    }
    // Households consume daily rations; births, deaths and cohort aging
    // must preserve the invariant: children + adults + elders == population.
    for(final h in homes.values.toList()) {
      final eaten=h.grain<h.population?h.grain:h.population;
      final shortage=h.population-eaten;
      var pop=h.population;
      var children=h.childCount.clamp(0,h.population).toInt();
      var elders=h.elderCount.clamp(0,h.population-children).toInt();
      var adults=h.population-children-elders;
      final yearEnd = state.day % 360 == 0;
      if (yearEnd) {
        final matured = children > 0 ? (children + 19) ~/ 20 : 0;
        final becameElder = adults > 0 ? (adults + 49) ~/ 50 : 0;
        children -= matured;
        adults += matured - becameElder;
        elders += becameElder;
      }
      if(shortage>0) {
        final deaths=((shortage+2)~/3).clamp(0,pop).toInt();
        pop -= deaths;
        final remainingCohorts = _cohortsAfterDeaths(
          deaths: deaths,
          children: children,
          adults: adults,
          elders: elders,
        );
        children = remainingCohorts[0];
        adults = remainingCohorts[1];
        elders = remainingCohorts[2];
      } else if(h.grain-eaten>=h.population*3&&state.day%90==0) {
        final births=h.population~/20;
        pop += births;
        children += births;
      }
      final aged=h.ageYears+(yearEnd?1:0);
      if (children + adults + elders != pop) {
        throw StateError('家庭年龄结构与人口总数不一致：' + h.id);
      }
      homes[h.id]=h.copyWith(grain:h.grain-eaten,population:pop,ageYears:aged,
        childCount:children,adultCount:adults,elderCount:elders);
      if(shortage>0) {
        final local = regions[h.regionId];
        if (local != null) {
          regions[local.id] = local.copyWith(order:(local.order-((shortage+9)~/10)).clamp(0,100).toInt());
        }
        notes.add(h.id+':口粮短缺 '+shortage.toString());
      }
    }
    // Seasonal/weather spoilage and regional supply-demand price convergence.
    final lossRate=state.season==ValleySeason.summer||state.weather==ValleyWeather.rain?3:1;
    for(final r in regions.values.toList()) {
      final regionalLossRate=(lossRate-r.storageProtection).clamp(0,lossRate).toInt();
      final loss=r.warehouse*regionalLossRate~/100;
      final supply=r.warehouse+r.market;
      final demand=homes.values.where((h)=>h.regionId==r.id).fold<int>(r.demandBonus+r.constructionDemand,(s,h)=>s+h.population);
      final target=(r.basePrice*(demand+1)~/ (supply+1)).clamp(1,r.basePrice*4).toInt();
      final priceStress = r.price > r.basePrice * 2 ? 2 : (r.price > r.basePrice ? 1 : 0);
      final weatherStress = state.weather == ValleyWeather.drought || state.weather == ValleyWeather.storm ? 1 : 0;
      regions[r.id]=r.copyWith(warehouse:r.warehouse-loss,
        price:(r.price*3+target)~/4,
        order:(r.order-priceStress-weatherStress).clamp(0,100).toInt());
      if(loss>0)notes.add(r.name+':仓储损耗 '+loss.toString()+' 石');
    }
    final next=SocietyWorldState(day:state.day+1,
      people:people.values.toList()..sort((a,b)=>a.id.compareTo(b.id)),
      households:homes.values.toList()..sort((a,b)=>a.id.compareTo(b.id)),
      regions:regions.values.toList()..sort((a,b)=>a.id.compareTo(b.id)),
      tasks:List.unmodifiable(deferred),completedTaskIds:List.unmodifiable(completed),weatherSeed:state.weatherSeed,taxCost:state.taxCost,version:state.version,couplingVersion:state.couplingVersion);
    return SocietySettlement(next,List.unmodifiable(notes));
  }
  String encode(SocietyWorldState state)=>jsonEncode(state.toJson());
  SocietyWorldState decode(String payload)=>SocietyWorldState.fromJson(jsonDecode(payload) as Map<String,dynamic>);
}
