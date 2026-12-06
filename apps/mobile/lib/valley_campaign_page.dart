import 'package:flutter/material.dart';

import 'domain/core_game_repository.dart';
import 'domain/valley_world_engine.dart';
import 'domain/society_simulation.dart';
import 'domain/society_construction.dart';
import 'domain/world_transaction_engine.dart';
import 'domain/world_map.dart';

class ValleyCampaignPage extends StatefulWidget {
  const ValleyCampaignPage({super.key, this.repository});
  final CoreGameRepository? repository;

  @override
  State<ValleyCampaignPage> createState() => _ValleyCampaignPageState();
}

class _ValleyCampaignPageState extends State<ValleyCampaignPage> {
  late final CoreGameRepository _repository;
  ValleyWorldState? _state;
  List<Map<String, Object?>> _ledger = [];
  List<Map<String, Object?>> _events = [];
  bool _loading = true;
  bool _busy = false;
  SocietyWorldState? _society;
  IntegratedWorldState? _integratedWorld;
  String _societyMessage = '社会模拟尚未载入';
  String _message = '河谷州等待主事人物作出第一项决策。';

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? CoreGameRepository();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await _repository.loadValleyWorldState();
      final ledger = await _repository.loadValleyLedger();
      final events = await _repository.loadValleyEvents();
      SocietyWorldState society;
      try {
        society = await _repository.loadSocietyWorldState();
        if (society.people.isEmpty && society.households.isEmpty && society.regions.isEmpty && society.tasks.isEmpty && society.completedTaskIds.isEmpty) {
          society = _initialSociety(state);
          await _repository.saveSocietyWorldState(society);
        }
      } catch (_) {
        society = _initialSociety(state);
      }
      var integrated = await _repository.loadIntegratedWorldState();
      final seedMap = _initialIntegratedWorld(state, _initialSociety(state)).map;
      final seededRegions = seedMap.nodes.map((node) => node.regionId).toSet();
      final mappedRegions = integrated.map.nodes.map((node) => node.regionId).toSet();
      if (integrated.schemaVersion < 2 ||
          !mappedRegions.containsAll(seededRegions)) {
        integrated = _upgradeLegacyWorldMap(integrated, state, society);
        await _repository.saveIntegratedWorldState(integrated);
      }
      society = integrated.society;
      if (!mounted) return;
      setState(() {
        _state = state;
        _ledger = ledger;
        _events = events;
        _society = society;
        _integratedWorld = integrated;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _message = '河谷州存档读取失败：$error';
        });
      }
    }
  }

  Future<void> _act(ValleyActionType action) async {
    final state = _state;
    final society = _society;
    if (_busy || state == null || society == null) return;
    setState(() => _busy = true);
    try {
      final tickId = 'world-${state.day}-${state.actorId}-${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final result = await _repository.settleWorldTick(
        tickId: tickId,
        action: action,
        actorId: state.actorId,
        initialSocietyState: society,
        initialIntegratedState: _integratedWorld,
      );
      final ledger = result.ledger;
      final events = result.events;
      if (!mounted) return;
      setState(() {
        _state = result.valley.state;
        _society = result.society.state;
        _integratedWorld = result.integrated ?? _integratedWorld;
        _ledger = ledger;
        _events = events;
        _message = result.valley.summary;
        _societyMessage = result.society.summaries.isEmpty
            ? '社会日结算完成'
            : result.society.summaries.join('；');
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = '世界事务未提交，两个日期及状态保持不变：$error';
          _societyMessage = '世界事务回滚：$error';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  SocietyWorldState _initialSociety(ValleyWorldState valley) => SocietyWorldState(day: valley.day, couplingVersion: SocietyValleyCoupler.currentCouplingVersion,
    people: [
      SocietyPerson(id: 'farmer_1', name: '田户·周', role: SocietyRole.farmer, skill: 2)
          .allocateSkills({SocietySkill.agriculture.name: 3}),
      SocietyPerson(id: 'merchant_1', name: '行商·沈', role: SocietyRole.merchant, skill: 2)
          .allocateSkills({SocietySkill.commerce.name: 3}),
      SocietyPerson(id: 'merchant_2', name: '行商·陆', role: SocietyRole.merchant, skill: 3, regionId: 'harbor'),
      SocietyPerson(id: 'merchant_3', name: '行商·许', role: SocietyRole.merchant, skill: 1, regionId: 'harbor'),
      SocietyPerson(id: 'carrier_1', name: '运夫·赵', role: SocietyRole.carrier)
          .allocateSkills({SocietySkill.logistics.name: 3}),
      SocietyPerson(id: 'official_1', name: '书吏·顾', role: SocietyRole.official)
          .allocateSkills({SocietySkill.construction.name: 3, SocietySkill.governance.name: 2}),
      SocietyPerson(id: 'engineer_1', name: '工程吏·韩', role: SocietyRole.official)
          .allocateSkills({SocietySkill.engineering.name: 3, SocietySkill.governance.name: 2}),
      SocietyPerson(id: 'doctor_1', name: '医者·白', role: SocietyRole.official)
          .allocateSkills({SocietySkill.medicine.name: 3, SocietySkill.publicHealth.name: 2}),
      SocietyPerson(id: 'artisan_1', name: '匠人·梁', role: SocietyRole.official)
          .allocateSkills({SocietySkill.craftsmanship.name: 3, SocietySkill.construction.name: 2}),
      SocietyPerson(id: 'guard_1', name: '守备·陆', role: SocietyRole.official)
          .allocateSkills({SocietySkill.fortification.name: 3, SocietySkill.tactics.name: 2}),
      SocietyPerson(id: 'forester_1', name: '林户·程', role: SocietyRole.farmer, regionId: 'northwood')
          .allocateSkills({SocietySkill.agriculture.name: 2, SocietySkill.craftsmanship.name: 1}),
      SocietyPerson(id: 'miner_1', name: '矿工·石', role: SocietyRole.carrier, regionId: 'ironridge')
          .allocateSkills({SocietySkill.engineering.name: 2, SocietySkill.logistics.name: 2}),
      SocietyPerson(id: 'farmer_2', name: '农户·田', role: SocietyRole.farmer, regionId: 'southplain')
          .allocateSkills({SocietySkill.agriculture.name: 3}),
      SocietyPerson(id: 'pass_guard_1', name: '关守·魏', role: SocietyRole.official, regionId: 'westpass')
          .allocateSkills({SocietySkill.fortification.name: 3, SocietySkill.tactics.name: 2}),
      SocietyPerson(id: 'merchant_4', name: '商贾·乔', role: SocietyRole.merchant, regionId: 'eastmarket')
          .allocateSkills({SocietySkill.commerce.name: 3}),
      SocietyPerson(id: 'fisher_1', name: '渔户·苏', role: SocietyRole.carrier, regionId: 'lakeland')
          .allocateSkills({SocietySkill.logistics.name: 2, SocietySkill.medicine.name: 1}),
      SocietyPerson(id: 'steward_capital', name: '王畿吏·陆', role: SocietyRole.official, regionId: 'capital')
          .allocateSkills({SocietySkill.governance.name: 3, SocietySkill.commerce.name: 2}),
      SocietyPerson(id: 'rider_north', name: '牧骑·拓', role: SocietyRole.carrier, regionId: 'northgrassland')
          .allocateSkills({SocietySkill.logistics.name: 2, SocietySkill.tactics.name: 2}),
      SocietyPerson(id: 'farmer_marsh', name: '泽民·沈', role: SocietyRole.farmer, regionId: 'southmarsh')
          .allocateSkills({SocietySkill.agriculture.name: 2, SocietySkill.publicHealth.name: 1}),
      SocietyPerson(id: 'frontier_guard', name: '屯守·戚', role: SocietyRole.official, regionId: 'frontier')
          .allocateSkills({SocietySkill.fortification.name: 2, SocietySkill.tactics.name: 3}),
    ],
    households: [
      SocietyHousehold(id: 'house_a', regionId: 'river', population: 60, grain: 240, farmland: 3, taxRate: 10, lastHarvestDay: valley.lastHarvestDay, lastTaxDay: valley.lastTaxDay, ownerId: 'house_a', childCount: 18, adultCount: 36, elderCount: 6),
      SocietyHousehold(id: 'house_b', regionId: 'river', population: 40, grain: 160, farmland: 2, taxRate: 15, lastHarvestDay: valley.lastHarvestDay, lastTaxDay: valley.lastTaxDay, ownerId: 'house_b', childCount: 12, adultCount: 24, elderCount: 4),
      const SocietyHousehold(id: 'house_harbor', regionId: 'harbor', population: 20, grain: 60, ownerId: 'house_harbor', childCount: 5, adultCount: 12, elderCount: 3),
      const SocietyHousehold(id: 'house_northwood', regionId: 'northwood', population: 18, grain: 70, farmland: 1, ownerId: 'house_northwood', childCount: 4, adultCount: 12, elderCount: 2),
      const SocietyHousehold(id: 'house_ironridge', regionId: 'ironridge', population: 14, grain: 48, ownerId: 'house_ironridge', childCount: 3, adultCount: 9, elderCount: 2),
      const SocietyHousehold(id: 'house_southplain', regionId: 'southplain', population: 35, grain: 140, farmland: 4, ownerId: 'house_southplain', childCount: 9, adultCount: 22, elderCount: 4),
      const SocietyHousehold(id: 'house_westpass', regionId: 'westpass', population: 12, grain: 42, ownerId: 'house_westpass', childCount: 2, adultCount: 8, elderCount: 2),
      const SocietyHousehold(id: 'house_eastmarket', regionId: 'eastmarket', population: 25, grain: 90, farmland: 1, ownerId: 'house_eastmarket', childCount: 6, adultCount: 16, elderCount: 3),
      const SocietyHousehold(id: 'house_lakeland', regionId: 'lakeland', population: 20, grain: 78, farmland: 2, ownerId: 'house_lakeland', childCount: 5, adultCount: 13, elderCount: 2),
      const SocietyHousehold(id: 'house_capital', regionId: 'capital', population: 40, grain: 120, farmland: 1, ownerId: 'house_capital', childCount: 8, adultCount: 25, elderCount: 7),
      const SocietyHousehold(id: 'house_northgrassland', regionId: 'northgrassland', population: 30, grain: 100, farmland: 2, ownerId: 'house_northgrassland', childCount: 6, adultCount: 20, elderCount: 4),
      const SocietyHousehold(id: 'house_southmarsh', regionId: 'southmarsh', population: 24, grain: 96, farmland: 2, ownerId: 'house_southmarsh', childCount: 5, adultCount: 16, elderCount: 3),
      const SocietyHousehold(id: 'house_frontier', regionId: 'frontier', population: 18, grain: 55, farmland: 1, ownerId: 'house_frontier', childCount: 4, adultCount: 12, elderCount: 2),
    ],
    regions: [
      SocietyRegion(id: 'river', name: '河谷州', warehouse: valley.grain, capacity: valley.granaryCapacity, market: valley.marketGrain, fieldGrain: valley.fieldGrain, basePrice: valley.grainPrice, price: valley.grainPrice, treasury: valley.treasury, order: valley.order, demandBonus: 8),
      SocietyRegion(id: 'harbor', name: '东港', warehouse: 20, capacity: 160, market: 5, basePrice: 14, price: 14, transportCost: 3, demandBonus: 16),
      const SocietyRegion(id: 'northwood', name: '北林郡', warehouse: 40, capacity: 180, basePrice: 12, price: 12, treasury: 35, demandBonus: 4),
      const SocietyRegion(id: 'ironridge', name: '铁岭郡', warehouse: 35, capacity: 140, basePrice: 18, price: 18, treasury: 45, demandBonus: 3),
      const SocietyRegion(id: 'southplain', name: '南原郡', warehouse: 60, capacity: 220, basePrice: 9, price: 9, treasury: 50, demandBonus: 8),
      const SocietyRegion(id: 'westpass', name: '西陉关', warehouse: 20, capacity: 120, basePrice: 15, price: 15, treasury: 70, demandBonus: 3),
      const SocietyRegion(id: 'eastmarket', name: '东市郡', warehouse: 50, capacity: 180, market: 12, basePrice: 11, price: 11, treasury: 65, demandBonus: 12),
      const SocietyRegion(id: 'lakeland', name: '泽湖郡', warehouse: 45, capacity: 200, market: 6, basePrice: 10, price: 10, treasury: 40, demandBonus: 5),
      const SocietyRegion(id: 'capital', name: '中州王畿', warehouse: 100, capacity: 300, market: 20, basePrice: 12, price: 12, treasury: 200, order: 82, demandBonus: 20),
      const SocietyRegion(id: 'northgrassland', name: '北原草原', warehouse: 40, capacity: 160, basePrice: 13, price: 13, treasury: 60, order: 48, demandBonus: 5),
      const SocietyRegion(id: 'southmarsh', name: '南泽水网', warehouse: 55, capacity: 210, market: 3, basePrice: 10, price: 10, treasury: 50, order: 56, demandBonus: 8),
      const SocietyRegion(id: 'frontier', name: '边疆屯垦', warehouse: 30, capacity: 150, basePrice: 15, price: 15, treasury: 40, order: 38, demandBonus: 4),
    ],
  );

  IntegratedWorldState _initialIntegratedWorld(
    ValleyWorldState valley,
    SocietyWorldState society,
  ) => IntegratedWorldState(
    society: society,
    land: [
      const WorldLandParcel(
        id: 'field-house-a', regionId: 'river', area: 3, quality: 68,
        ownerId: 'house_a', use: WorldLandUse.farmland,
      ),
      const WorldLandParcel(
        id: 'field-house-b', regionId: 'river', area: 2, quality: 52,
        ownerId: 'house_b', use: WorldLandUse.farmland,
      ),
      const WorldLandParcel(id: 'field-northwood', regionId: 'northwood', area: 1, quality: 66, ownerId: 'house_northwood', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'field-southplain', regionId: 'southplain', area: 4, quality: 84, ownerId: 'house_southplain', use: WorldLandUse.farmland, irrigation: 15),
      const WorldLandParcel(id: 'field-eastmarket', regionId: 'eastmarket', area: 1, quality: 58, ownerId: 'house_eastmarket', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'field-lakeland', regionId: 'lakeland', area: 2, quality: 72, ownerId: 'house_lakeland', use: WorldLandUse.farmland, irrigation: 20),
      const WorldLandParcel(id: 'site-harbor', regionId: 'harbor', area: 40, quality: 30, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-northwood', regionId: 'northwood', area: 40, quality: 40, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-ironridge', regionId: 'ironridge', area: 50, quality: 35, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-southplain', regionId: 'southplain', area: 40, quality: 45, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-westpass', regionId: 'westpass', area: 40, quality: 50, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-eastmarket', regionId: 'eastmarket', area: 40, quality: 38, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-lakeland', regionId: 'lakeland', area: 40, quality: 55, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'field-capital', regionId: 'capital', area: 1, quality: 62, ownerId: 'house_capital', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'field-northgrassland', regionId: 'northgrassland', area: 2, quality: 55, ownerId: 'house_northgrassland', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'field-southmarsh', regionId: 'southmarsh', area: 2, quality: 68, irrigation: 25, ownerId: 'house_southmarsh', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'field-frontier', regionId: 'frontier', area: 1, quality: 48, ownerId: 'house_frontier', use: WorldLandUse.farmland),
      const WorldLandParcel(id: 'site-capital', regionId: 'capital', area: 60, quality: 35, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-northgrassland', regionId: 'northgrassland', area: 50, quality: 45, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-southmarsh', regionId: 'southmarsh', area: 40, quality: 55, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      const WorldLandParcel(id: 'site-frontier', regionId: 'frontier', area: 50, quality: 40, ownerId: 'player', use: WorldLandUse.wilderness, title: WorldLandTitle.crown),
      for (var index = 1; index <= 8; index++)
        WorldLandParcel(
          id: 'crown-site-$index',
          regionId: 'river',
          area: 40,
          quality: 35,
          ownerId: 'player',
          use: WorldLandUse.wilderness,
          title: WorldLandTitle.crown,
        ),
    ],
    map: const WorldMapState(
      width: 100,
      height: 100,
      nodes: [
        WorldMapNode(id: 'node-river', regionId: 'river', name: '河谷州', x: 48, y: 52,
          terrain: WorldTerrain.plains, strategicValue: 70, resourceTags: ['grain', 'timber']),
        WorldMapNode(id: 'node-harbor', regionId: 'harbor', name: '东港', x: 78, y: 70,
          terrain: WorldTerrain.coast, strategicValue: 85, resourceTags: ['trade', 'salt', 'fish']),
        WorldMapNode(id: 'node-northwood', regionId: 'northwood', name: '北林郡', x: 42, y: 20,
          terrain: WorldTerrain.forest, elevation: 25, strategicValue: 45, resourceTags: ['timber', 'herbs']),
        WorldMapNode(id: 'node-ironridge', regionId: 'ironridge', name: '铁岭郡', x: 18, y: 28,
          terrain: WorldTerrain.mountain, elevation: 82, strategicValue: 80, resourceTags: ['iron', 'stone']),
        WorldMapNode(id: 'node-southplain', regionId: 'southplain', name: '南原郡', x: 48, y: 82,
          terrain: WorldTerrain.plains, strategicValue: 55, resourceTags: ['grain', 'livestock']),
        WorldMapNode(id: 'node-westpass', regionId: 'westpass', name: '西陉关', x: 12, y: 58,
          terrain: WorldTerrain.hills, elevation: 55, strategicValue: 95, resourceTags: ['stone', 'defense']),
        WorldMapNode(id: 'node-eastmarket', regionId: 'eastmarket', name: '东市郡', x: 82, y: 38,
          terrain: WorldTerrain.plains, strategicValue: 75, resourceTags: ['trade', 'craft']),
        WorldMapNode(id: 'node-lakeland', regionId: 'lakeland', name: '泽湖郡', x: 68, y: 56,
          terrain: WorldTerrain.marsh, elevation: 8, strategicValue: 50, resourceTags: ['fish', 'herbs']),
        WorldMapNode(id: 'node-capital', regionId: 'capital', name: '中州王畿', x: 52, y: 43,
          terrain: WorldTerrain.plains, strategicValue: 100, resourceTags: ['administration', 'craft', 'trade']),
        WorldMapNode(id: 'node-northgrassland', regionId: 'northgrassland', name: '北原草原', x: 67, y: 8,
          terrain: WorldTerrain.plains, elevation: 18, strategicValue: 78, resourceTags: ['horses', 'livestock', 'leather']),
        WorldMapNode(id: 'node-southmarsh', regionId: 'southmarsh', name: '南泽水网', x: 91, y: 88,
          terrain: WorldTerrain.marsh, elevation: 5, strategicValue: 62, resourceTags: ['rice', 'fish', 'herbs']),
        WorldMapNode(id: 'node-frontier', regionId: 'frontier', name: '边疆屯垦', x: 7, y: 88,
          terrain: WorldTerrain.hills, elevation: 35, strategicValue: 90, resourceTags: ['grain', 'iron', 'defense']),
      ],
      routes: [
        WorldMapRoute(id: 'road-river-north', fromRegionId: 'river', toRegionId: 'northwood', distance: 3, terrain: WorldTerrain.forest, roadLevel: 1, danger: 12),
        WorldMapRoute(id: 'road-river-south', fromRegionId: 'river', toRegionId: 'southplain', distance: 2, terrain: WorldTerrain.plains, roadLevel: 2, danger: 5),
        WorldMapRoute(id: 'road-river-west', fromRegionId: 'river', toRegionId: 'westpass', distance: 4, terrain: WorldTerrain.hills, roadLevel: 0, danger: 25),
        WorldMapRoute(id: 'road-river-harbor', fromRegionId: 'river', toRegionId: 'harbor', distance: 5, terrain: WorldTerrain.river, roadLevel: 1, danger: 10, toll: 1),
        WorldMapRoute(id: 'road-north-iron', fromRegionId: 'northwood', toRegionId: 'ironridge', distance: 4, terrain: WorldTerrain.mountain, roadLevel: 0, danger: 35),
        WorldMapRoute(id: 'road-iron-west', fromRegionId: 'ironridge', toRegionId: 'westpass', distance: 3, terrain: WorldTerrain.mountain, roadLevel: 1, danger: 22),
        WorldMapRoute(id: 'road-west-east', fromRegionId: 'westpass', toRegionId: 'eastmarket', distance: 6, terrain: WorldTerrain.hills, roadLevel: 1, danger: 18),
        WorldMapRoute(id: 'road-harbor-east', fromRegionId: 'harbor', toRegionId: 'eastmarket', distance: 2, terrain: WorldTerrain.coast, roadLevel: 2, danger: 8),
        WorldMapRoute(id: 'road-east-lake', fromRegionId: 'eastmarket', toRegionId: 'lakeland', distance: 3, terrain: WorldTerrain.marsh, roadLevel: 1, danger: 15),
        WorldMapRoute(id: 'road-lake-south', fromRegionId: 'lakeland', toRegionId: 'southplain', distance: 3, terrain: WorldTerrain.plains, roadLevel: 1, danger: 7),
        WorldMapRoute(id: 'road-south-harbor', fromRegionId: 'southplain', toRegionId: 'harbor', distance: 4, terrain: WorldTerrain.river, roadLevel: 0, danger: 20),
        WorldMapRoute(id: 'road-river-capital', fromRegionId: 'river', toRegionId: 'capital', distance: 2, terrain: WorldTerrain.plains, roadLevel: 3, danger: 3, toll: 1),
        WorldMapRoute(id: 'road-capital-east', fromRegionId: 'capital', toRegionId: 'eastmarket', distance: 3, terrain: WorldTerrain.plains, roadLevel: 2, danger: 5, toll: 2),
        WorldMapRoute(id: 'road-capital-north', fromRegionId: 'capital', toRegionId: 'northgrassland', distance: 6, terrain: WorldTerrain.plains, roadLevel: 1, danger: 18),
        WorldMapRoute(id: 'road-north-grasswood', fromRegionId: 'northgrassland', toRegionId: 'northwood', distance: 3, terrain: WorldTerrain.forest, roadLevel: 1, danger: 10),
        WorldMapRoute(id: 'road-capital-west', fromRegionId: 'capital', toRegionId: 'westpass', distance: 5, terrain: WorldTerrain.hills, roadLevel: 1, danger: 15),
        WorldMapRoute(id: 'road-west-frontier', fromRegionId: 'westpass', toRegionId: 'frontier', distance: 4, terrain: WorldTerrain.hills, roadLevel: 0, danger: 28),
        WorldMapRoute(id: 'road-frontier-south', fromRegionId: 'frontier', toRegionId: 'southplain', distance: 5, terrain: WorldTerrain.plains, roadLevel: 1, danger: 20),
        WorldMapRoute(id: 'road-south-marsh', fromRegionId: 'southplain', toRegionId: 'southmarsh', distance: 3, terrain: WorldTerrain.marsh, roadLevel: 1, danger: 12),
        WorldMapRoute(id: 'road-marsh-lake', fromRegionId: 'southmarsh', toRegionId: 'lakeland', distance: 3, terrain: WorldTerrain.river, roadLevel: 1, danger: 10),
        WorldMapRoute(id: 'road-capital-harbor', fromRegionId: 'capital', toRegionId: 'harbor', distance: 5, terrain: WorldTerrain.river, roadLevel: 2, danger: 8, toll: 2),
        WorldMapRoute(id: 'road-capital-south', fromRegionId: 'capital', toRegionId: 'southplain', distance: 4, terrain: WorldTerrain.plains, roadLevel: 1, danger: 8),
        WorldMapRoute(id: 'road-marsh-harbor', fromRegionId: 'southmarsh', toRegionId: 'harbor', distance: 5, terrain: WorldTerrain.coast, roadLevel: 1, danger: 15),
      ],
    ),
    stocks: const [
      WorldResourceStock(
        regionId: 'river',
        items: {'timber': 400, 'stone': 600, 'iron': 300, 'herbs': 120},
      ),
      WorldResourceStock(
        regionId: 'harbor',
        items: {'timber': 100, 'stone': 100, 'iron': 60, 'herbs': 40},
      ),
      WorldResourceStock(regionId: 'northwood', items: {'timber': 260, 'stone': 35, 'iron': 15, 'herbs': 90}),
      WorldResourceStock(regionId: 'ironridge', items: {'timber': 30, 'stone': 280, 'iron': 240, 'herbs': 10}),
      WorldResourceStock(regionId: 'southplain', items: {'timber': 80, 'stone': 90, 'iron': 35, 'herbs': 30}),
      WorldResourceStock(regionId: 'westpass', items: {'timber': 55, 'stone': 220, 'iron': 70, 'herbs': 20}),
      WorldResourceStock(regionId: 'eastmarket', items: {'timber': 120, 'stone': 110, 'iron': 95, 'herbs': 60}),
      WorldResourceStock(regionId: 'lakeland', items: {'timber': 75, 'stone': 65, 'iron': 25, 'herbs': 130}),
      WorldResourceStock(regionId: 'capital', items: {'timber': 160, 'stone': 180, 'iron': 130, 'herbs': 90}),
      WorldResourceStock(regionId: 'northgrassland', items: {'timber': 45, 'stone': 60, 'iron': 35, 'herbs': 25, 'leather': 100}),
      WorldResourceStock(regionId: 'southmarsh', items: {'timber': 90, 'stone': 45, 'iron': 20, 'herbs': 150}),
      WorldResourceStock(regionId: 'frontier', items: {'timber': 70, 'stone': 110, 'iron': 90, 'herbs': 20}),
    ],
    health: const [
      WorldHealthRecord(householdId: 'house_a', sanitation: 55, nutrition: 70),
      WorldHealthRecord(householdId: 'house_b', sanitation: 45, nutrition: 65),
      WorldHealthRecord(householdId: 'house_harbor', sanitation: 68, nutrition: 72),
      WorldHealthRecord(householdId: 'house_northwood', sanitation: 72, nutrition: 75),
      WorldHealthRecord(householdId: 'house_ironridge', sanitation: 55, nutrition: 62),
      WorldHealthRecord(householdId: 'house_southplain', sanitation: 64, nutrition: 78),
      WorldHealthRecord(householdId: 'house_westpass', sanitation: 58, nutrition: 66),
      WorldHealthRecord(householdId: 'house_eastmarket', sanitation: 70, nutrition: 74),
      WorldHealthRecord(householdId: 'house_lakeland', sanitation: 52, nutrition: 70),
      WorldHealthRecord(householdId: 'house_capital', sanitation: 82, nutrition: 80),
      WorldHealthRecord(householdId: 'house_northgrassland', sanitation: 60, nutrition: 72),
      WorldHealthRecord(householdId: 'house_southmarsh', sanitation: 48, nutrition: 74),
      WorldHealthRecord(householdId: 'house_frontier', sanitation: 42, nutrition: 60),
    ],
    contractors: const [
      WorldContractor(
        id: 'builders-guild',
        regionId: 'river',
        name: '河谷营造行会',
        skills: {
          'construction': 20,
          'fortification': 15,
          'engineering': 20,
          'governance': 20,
          'craftsmanship': 10,
          'medicine': 10,
          'publicHealth': 8,
          'anatomy': 8,
          'physiology': 8,
          'herbalism': 8,
          'acupuncture': 8,
          'agriculture': 5,
          'commerce': 5,
          'logistics': 5,
          'tactics': 8,
        },
        availableLabor: 60,
        reputation: 75,
      ),
      WorldContractor(
        id: 'northwood-builders', regionId: 'northwood', name: '北林木作行',
        skills: {'construction': 6, 'craftsmanship': 8, 'engineering': 3},
        availableLabor: 24, reputation: 68,
      ),
      WorldContractor(
        id: 'ironridge-miners', regionId: 'ironridge', name: '铁岭矿作队',
        skills: {'construction': 8, 'engineering': 10, 'craftsmanship': 5, 'fortification': 3},
        availableLabor: 32, reputation: 72,
      ),
      WorldContractor(
        id: 'harbor-shipwrights', regionId: 'harbor', name: '东港营造商会',
        skills: {'construction': 8, 'engineering': 6, 'craftsmanship': 10, 'logistics': 8},
        availableLabor: 28, reputation: 80,
      ),
      WorldContractor(
        id: 'capital-works', regionId: 'capital', name: '王畿营造监',
        skills: {'construction': 15, 'engineering': 12, 'craftsmanship': 12, 'governance': 15, 'fortification': 8},
        availableLabor: 70, reputation: 92,
      ),
      WorldContractor(
        id: 'grassland-caravan-builders', regionId: 'northgrassland', name: '北原车马行',
        skills: {'construction': 5, 'craftsmanship': 8, 'logistics': 12, 'engineering': 3},
        availableLabor: 24, reputation: 70,
      ),
      WorldContractor(
        id: 'frontier-engineers', regionId: 'frontier', name: '边军营造队',
        skills: {'construction': 9, 'engineering': 10, 'fortification': 12, 'tactics': 8},
        availableLabor: 36, reputation: 76,
      ),
      WorldContractor(
        id: 'westpass-garrison-builders', regionId: 'westpass', name: '西陉关营造队',
        skills: {'construction': 8, 'engineering': 7, 'fortification': 12, 'craftsmanship': 5},
        availableLabor: 30, reputation: 78,
      ),
    ],
  );

  IntegratedWorldState _upgradeLegacyWorldMap(
    IntegratedWorldState current,
    ValleyWorldState valley,
    SocietyWorldState legacySociety,
  ) {
    final seed = _initialIntegratedWorld(valley, _initialSociety(valley));
    final baseSociety = current.society.regions.isEmpty
        ? legacySociety
        : current.society;
    final people = [...baseSociety.people];
    final personIds = people.map((person) => person.id).toSet();
    people.addAll(seed.society.people.where((person) => personIds.add(person.id)));
    final households = [...baseSociety.households];
    final householdIds = households.map((home) => home.id).toSet();
    households.addAll(seed.society.households.where((home) => householdIds.add(home.id)));
    final regions = [...baseSociety.regions];
    final regionIds = regions.map((region) => region.id).toSet();
    regions.addAll(seed.society.regions.where((region) => regionIds.add(region.id)));
    final mergedSociety = SocietyWorldState(
      day: baseSociety.day,
      people: people,
      households: households,
      regions: regions,
      tasks: baseSociety.tasks,
      completedTaskIds: baseSociety.completedTaskIds,
      weatherSeed: baseSociety.weatherSeed,
      taxCost: baseSociety.taxCost,
      version: baseSociety.version,
      couplingVersion: baseSociety.couplingVersion,
    );

    final land = [...current.land];
    final landIds = land.map((parcel) => parcel.id).toSet();
    land.addAll(seed.land.where((parcel) => landIds.add(parcel.id)));
    final stocks = [...current.stocks];
    final stockRegions = stocks.map((stock) => stock.regionId).toSet();
    stocks.addAll(seed.stocks.where((stock) => stockRegions.add(stock.regionId)));
    final health = [...current.health];
    final healthHouseholds = health.map((record) => record.householdId).toSet();
    health.addAll(seed.health.where((record) => healthHouseholds.add(record.householdId)));
    final contractors = [...current.contractors];
    final contractorIds = contractors.map((item) => item.id).toSet();
    contractors.addAll(seed.contractors.where((item) => contractorIds.add(item.id)));

    final mapNodes = <WorldMapNode>[];
    final mappedRegions = <String>{};
    final nodeIds = <String>{};
    for (final node in current.map.nodes) {
      if (regionIds.contains(node.regionId) &&
          !mappedRegions.contains(node.regionId) &&
          !nodeIds.contains(node.id)) {
        mappedRegions.add(node.regionId);
        nodeIds.add(node.id);
        mapNodes.add(node);
      }
    }
    for (final node in seed.map.nodes) {
      if (mappedRegions.add(node.regionId) && nodeIds.add(node.id)) {
        mapNodes.add(node);
      }
    }
    for (var index = 0; index < regions.length; index++) {
      final region = regions[index];
      if (!mappedRegions.add(region.id)) continue;
      final nodeId = 'node-${region.id}';
      if (nodeIds.add(nodeId)) {
        mapNodes.add(WorldMapNode(
          id: nodeId,
          regionId: region.id,
          name: region.name,
          x: 8 + (index * 17) % 84,
          y: 8 + (index * 29) % 84,
          terrain: WorldTerrain.plains,
        ));
      }
    }
    final mapRoutes = <WorldMapRoute>[];
    final routeIds = <String>{};
    for (final route in current.map.routes) {
      if (mappedRegions.contains(route.fromRegionId) &&
          mappedRegions.contains(route.toRegionId) &&
          routeIds.add(route.id)) {
        mapRoutes.add(route);
      }
    }
    for (final route in seed.map.routes) {
      if (mappedRegions.contains(route.fromRegionId) &&
          mappedRegions.contains(route.toRegionId) &&
          routeIds.add(route.id)) {
        mapRoutes.add(route);
      }
    }
    return IntegratedWorldState(
      society: mergedSociety,
      land: land,
      buildings: current.buildings,
      projects: current.projects,
      stocks: stocks,
      health: health,
      contractors: contractors,
      events: current.events,
      schemaVersion: current.schemaVersion < 2 ? 2 : current.schemaVersion,
      map: WorldMapState(
        width: current.map.width > seed.map.width ? current.map.width : seed.map.width,
        height: current.map.height > seed.map.height ? current.map.height : seed.map.height,
        nodes: mapNodes,
        routes: mapRoutes,
      ),
    );
  }

  Future<void> _scheduleSocietyTask(
    SocietyAction action,
    SocietyRole role, {
    String? householdId,
    String? targetRegionId,
    int amount = 5,
    int priority = 0,
    String regionId = 'river',
    List<String> dependsOn = const [],
    Map<SocietyRole, int>? crewOverride,
    SocietySkill? trainingSkill,
  }) async {
    final world = _integratedWorld;
    final state = world?.society ?? _society;
    if (_busy || state == null || world == null) return;

    final taskId = 'task-${state.day}-${action.name}-${state.tasks.length}';
    SocietyTask? task;
    if (action == SocietyAction.trainSkill && trainingSkill != null) {
      final candidates = state.people.where((person) =>
          person.active && person.energy >= 2 && person.regionId == regionId).toList()
        ..sort((a, b) {
          final skillOrder = b.skillRank(trainingSkill).compareTo(a.skillRank(trainingSkill));
          if (skillOrder != 0) return skillOrder;
          final energyOrder = b.energy.compareTo(a.energy);
          return energyOrder != 0 ? energyOrder : a.id.compareTo(b.id);
        });
      if (candidates.length >= 2) {
        task = SocietyTask(
          id: taskId,
          action: action,
          actorIds: [candidates.first.id, candidates.last.id],
          regionId: regionId,
          householdId: householdId,
          targetRegionId: targetRegionId,
          amount: amount,
        );
      }
    } else {
      task = const SocietyTaskPlanner().assign(
        state: state,
        taskId: taskId,
        action: action,
        regionId: regionId,
        crew: crewOverride ?? {role: 1},
        householdId: householdId,
        targetRegionId: targetRegionId,
        amount: amount,
      );
    }
    if (task == null) {
      if (mounted) setState(() => _societyMessage = '没有符合岗位、精力要求的可用人物');
      return;
    }
    final queued = SocietyTask(
      id: task.id,
      action: task.action,
      actorIds: task.actorIds,
      regionId: task.regionId,
      householdId: task.householdId,
      targetRegionId: task.targetRegionId,
      amount: task.amount,
      priority: priority,
      dependsOn: dependsOn,
      trainingSkill: trainingSkill,
    );
    await _runIntegratedIntents(
      [
        WorldIntent(
          id: 'schedule:${queued.id}',
          type: WorldIntentType.scheduleSocietyTask,
          regionId: queued.regionId,
          actorIds: queued.actorIds,
          societyTask: queued,
        ),
      ],
      message: '已排入统一世界任务队列：${queued.id}',
    );
  }

  Future<void> _editPersonSkills(SocietyPerson person) async {
    final state = _society;
    if (state == null || _busy) return;
    var selectedSkill = SocietySkill.agriculture;
    var allocation = Map<String, int>.from(person.skills);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) {
          final currentRank = allocation[selectedSkill.name] ?? 0;
          final used = allocation.values.fold<int>(0, (sum, value) => sum + value);
          return AlertDialog(
            title: Text('技能配置 · ${person.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('可分配技能点：${person.skillPointBudget - used}/${person.skillPointBudget}'),
                DropdownButton<SocietySkill>(
                  value: selectedSkill,
                  isExpanded: true,
                  items: SocietySkill.values.map((skill) => DropdownMenuItem(
                    value: skill,
                    child: Text(skill.name),
                  )).toList(),
                  onChanged: (value) {
                    if (value != null) refreshDialog(() => selectedSkill = value);
                  },
                ),
                Slider(
                  value: currentRank.toDouble(),
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: '$currentRank',
                  onChanged: (value) {
                    refreshDialog(() {
                      final next = Map<String, int>.from(allocation);
                      next[selectedSkill.name] = value.round();
                      final points = next.values.fold<int>(0, (sum, rank) => sum + rank);
                      if (points <= person.skillPointBudget) allocation = next;
                    });
                  },
                ),
                Text('当前技能等级：$currentRank · 总分配：$used'),
                const Text('技能不能凭空提升：等级受人物经验与成长额度约束，专业任务还需要训练或导师指导。'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  try {
                    await _runIntegratedIntents(
                      [
                        WorldIntent(
                          id: 'skills:${person.id}:${state.day}',
                          type: WorldIntentType.allocatePersonSkills,
                          regionId: person.regionId,
                          actorIds: [person.id],
                          personId: person.id,
                          skillAllocation: allocation,
                        ),
                      ],
                      message: '已保存 ${person.name} 的技能配置',
                    );
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  } catch (error) {
                    if (mounted) setState(() => _societyMessage = '技能配置未保存：$error');
                  }
                },
                child: const Text('保存配置'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _runIntegratedIntents(
    List<WorldIntent> intents, {
    required String message,
  }) async {
    final world = _integratedWorld;
    if (_busy || world == null) return;
    setState(() => _busy = true);
    try {
      final tickId = 'construction-${world.society.day}-${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final result = await _repository.executeIntegratedWorldTick(
        tickId: tickId,
        initialState: world,
        intents: intents,
        advanceDay: false,
      );
      final ledger = await _repository.loadValleyLedger();
      final events = await _repository.loadValleyEvents();
      if (!mounted) return;
      setState(() {
        _integratedWorld = result.state;
        _society = result.state.society;
        _ledger = ledger;
        _events = events;
        _societyMessage = result.summaries.isEmpty
            ? message
            : result.summaries.join('；');
      });
    } catch (error) {
      if (mounted) setState(() => _societyMessage = '世界建设事务回滚：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approveWorldPlan(WorldPlanProposal proposal) async {
    await _runIntegratedIntents(
      [proposal.intent],
      message: '已批准规划：${proposal.rationale}',
    );
  }

  Future<void> _advanceConstructionProject(
    SocietyConstructionProject project,
  ) async {
    await _runIntegratedIntents(
      [
        WorldIntent(
          id: 'advance:${project.id}:${project.progress}',
          type: WorldIntentType.advanceConstruction,
          regionId: project.regionId,
          projectId: project.id,
          actorIds: project.workerIds,
        ),
      ],
      message: '工程已推进',
    );
  }

  Future<void> _commissionConstructionProject(
    SocietyConstructionProject project,
  ) async {
    final world = _integratedWorld;
    if (world == null) return;
    final candidates = world.society.people.where((person) =>
        person.regionId == project.regionId &&
        person.active &&
        (person.skillRank(SocietySkill.engineering) > 0 ||
            person.skillRank(SocietySkill.governance) > 0)).toList()
      ..sort((a, b) => (b.skillRank(SocietySkill.engineering) +
          b.skillRank(SocietySkill.governance)).compareTo(
          a.skillRank(SocietySkill.engineering) +
          a.skillRank(SocietySkill.governance)));
    final inspectors = <String>[];
    var engineering = 0;
    var governance = 0;
    for (final person in candidates) {
      inspectors.add(person.id);
      engineering += person.skillRank(SocietySkill.engineering);
      governance += person.skillRank(SocietySkill.governance);
      if (engineering >= 3 && governance >= 2) break;
    }
    if (engineering < 3 || governance < 2) {
      setState(() => _societyMessage = '缺少工程与治理资质，暂不能验收');
      return;
    }
    await _runIntegratedIntents(
      [
        WorldIntent(
          id: 'commission:${project.id}',
          type: WorldIntentType.commissionConstruction,
          regionId: project.regionId,
          projectId: project.id,
          actorIds: inspectors,
        ),
      ],
      message: '建筑已验收',
    );
  }

  Future<void> _advanceSocietyDay() => _act(ValleyActionType.advanceDay);

  Widget _buildIntegratedWorldPanel() {
    final world = _integratedWorld;
    if (world == null) return const SizedBox.shrink();
    final proposals = const WorldAutoPlanner().propose(
      world,
      requesterId: 'player',
    );
    final labor = const WorldTransactionEngine().laborByRegion(world);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('统一世界事务 · 土地 / 建筑 / 人口 / 教育 / 医疗',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('世界版本：${world.schemaVersion} · 交叉结算版本：${world.society.couplingVersion}'),
            Text('地区：${world.society.regions.length} · 道路：${world.map.routes.length} · 地块：${world.land.length} · 建筑：${world.buildings.length} · 在建工程：${world.projects.length}'),
            const SizedBox(height: 10),
            const Text('世界地图 · 多地区交通网络', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Container(
              height: 280,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF17242B),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(8),
              child: CustomPaint(
                painter: _WorldMapPainter(world.map),
                child: const SizedBox.expand(),
              ),
            ),
            const SizedBox(height: 8),
            const Text('道路粗细表示等级，颜色表示基础危险度；实际风险还会受沿线战略价值与城防设施影响。'),
            ...world.map.routes.map((route) {
              final from = world.map.nodeForRegion(route.fromRegionId)?.name ?? route.fromRegionId;
              final to = world.map.nodeForRegion(route.toRegionId)?.name ?? route.toRegionId;
              return Text('$from — $to · 距离 ${route.distance} · 通行成本 ${route.travelCost} · 关费 ${route.toll} · 基础危险度 ${route.danger} · ${route.enabled ? '通行' : '中断'}');
            }),
            const Divider(),
            const Text('地区劳动力', style: TextStyle(fontWeight: FontWeight.bold)),
            ...labor.map((item) => Text(
              '${item.regionId}：成年人口 ${item.totalAdults} · 可用劳动力 ${item.availableLabor} · 建筑占用 ${item.buildingDemand} · 疾病损失 ${item.diseaseLoss}',
            )),
            const Divider(),
            const Text('现有建筑', style: TextStyle(fontWeight: FontWeight.bold)),
            if (world.buildings.isEmpty)
              const Text('尚无正式建筑。')
            else
              ...world.buildings.map((building) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${building.type.name} · ${building.id}'),
                subtitle: Text('等级 ${building.level} · 完好度 ${building.condition}% · 地区 ${building.regionId}'),
              )),
            const Divider(),
            const Text('建设项目', style: TextStyle(fontWeight: FontWeight.bold)),
            if (world.projects.isEmpty)
              const Text('当前没有在建项目。')
            else
              ...world.projects.map((project) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${project.type.name} · ${project.id} · ${project.delegated ? '委托施工' : '自建施工'}'),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(value: project.progress / 100),
                    Text('工程进度 ${project.progress}%'),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _busy ? null : () => _advanceConstructionProject(project),
                          child: const Text('推进工程'),
                        ),
                        if (project.progress >= 100)
                          TextButton(
                            onPressed: _busy ? null : () => _commissionConstructionProject(project),
                            child: const Text('竣工验收'),
                          ),
                      ],
                    ),
                  ],
                ),
              )),
            const Divider(),
            const Text('自动规划建议 · 必须人工批准', style: TextStyle(fontWeight: FontWeight.bold)),
            if (proposals.isEmpty)
              const Text('当前没有满足条件且有可用地块的建设建议。')
            else
              ...proposals.map((proposal) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  proposal.intent.buildingType?.name ??
                      (proposal.intent.type == WorldIntentType.repairBuilding
                          ? '修缮现有建筑'
                          : '升级现有建筑'),
                ),
                subtitle: Text(proposal.rationale +
                    (proposal.intent.delegated ? ' · 委托：${proposal.intent.contractorId}' : ' · 自建')),
                trailing: TextButton(
                  onPressed: _busy ? null : () => _approveWorldPlan(proposal),
                  child: const Text('批准'),
                ),
              )),
            const Divider(),
            const Text('土地与地力', style: TextStyle(fontWeight: FontWeight.bold)),
            ...world.land.take(8).map((parcel) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${parcel.id} · ${parcel.use.name} · 面积 ${parcel.area} · 地力 ${parcel.quality} · 权利人 ${parcel.ownerId}',
                    ),
                  ),
                  if (parcel.ownerId == 'house_a' &&
                      parcel.title == WorldLandTitle.private &&
                      parcel.use == WorldLandUse.farmland)
                    TextButton(
                      onPressed: _busy ? null : () => _runIntegratedIntents(
                        [
                          WorldIntent(
                            id: 'land-transfer:${parcel.id}:${world.society.day}',
                            type: WorldIntentType.transferLand,
                            regionId: parcel.regionId,
                            requesterId: parcel.ownerId,
                            parcelId: parcel.id,
                            targetOwnerId: 'house_b',
                          ),
                        ],
                        message: '地块 ${parcel.id} 已转让给 house_b',
                      ),
                      child: const Text('转让给 house_b'),
                    ),
                ],
              ),
            )),
            const Divider(),
            const Text('健康与疾病负担', style: TextStyle(fontWeight: FontWeight.bold)),
            ...world.health.map((record) => Text(
              '${record.householdId} · 疾病负担 ${record.diseaseBurden} · 卫生 ${record.sanitation} · 营养 ${record.nutrition}',
            )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(
        title: const Text('万道长生 · 河谷诸郡'),
        actions: [
          IconButton(
            tooltip: '刷新世界状态',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : state == null
              ? Center(child: Text(_message))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('世界概况',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                              Text(_message),
                              const Text('第一课：观察田间、仓廪、市场、官库与主事人物。'),
                              const SizedBox(height: 8),
                              _metric('世界日期', '第 ${state.day} 日'),
                              _metric('人口', '${state.population}'),
                              _metric('田间粮食', '${state.fieldGrain} 石'),
                              _metric('仓储粮食', '${state.grain}/${state.granaryCapacity} 石'),
                              _metric('财政', '${state.treasury} 两'),
                              _metric('地区秩序', '${state.order}'),
                              _metric('主事精力', '${state.actorEnergy}/10'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _actionButton('组织生产', '按季节、天气、土地地力和人物能力结算田间收获', ValleyActionType.harvest),
                      _actionButton('粮食入仓', '将田间粮食转入仓储并受容量限制', ValleyActionType.store),
                      _actionButton('跨区运输', '消耗运输能力并影响两地供需', ValleyActionType.transport),
                      _actionButton('市场贸易', '根据市场供需和价格结算贸易', ValleyActionType.openTrade),
                      _actionButton('征收税粮', '根据家庭土地和税率结算财政', ValleyActionType.collectTax),
                      _actionButton('赈济', '消耗财政与粮食改善人口生存和秩序', ValleyActionType.relief),
                      _actionButton('休整', '恢复主事人物行动精力', ValleyActionType.rest),
                      _actionButton('推进一日', '统一结算社会、人口、健康、市场和建筑维护', ValleyActionType.advanceDay),
                      const SizedBox(height: 12),
                      _buildSocietyPanel(),
                      const SizedBox(height: 12),
                      _buildIntegratedWorldPanel(),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('最近资源流水',
                                  style: TextStyle(fontWeight: FontWeight.bold)),
                              if (_ledger.isEmpty)
                                const Text('暂无资源流水')
                              else
                                ..._ledger.take(8).map((entry) => Text(
                                  '${entry['resource'] ?? '资源'} · ${entry['delta'] ?? 0}',
                                )),
                              const Divider(),
                              const Text('最近世界事件',
                                  style: TextStyle(fontWeight: FontWeight.bold)),
                              if (_events.isEmpty)
                                const Text('暂无世界事件')
                              else
                                ..._events.take(8).map((entry) => Text(
                                  '${entry['event_type'] ?? '事件'} · ${entry['day'] ?? ''} 日',
                                )),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSocietyPanel() {
    final state = _society;
    if (state == null) return const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('社会模拟载入中')));
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('河谷诸郡社会运行面板', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      Text('社会日 ${state.day} · ${state.season.name} · ${state.weather.name} · 人口 ${state.households.fold<int>(0, (sum, h) => sum + h.population)}'),
      const Divider(),
      const Text('独立人物'),
      ...state.people.map((p) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text('${p.name} · ${p.role.name}'),
        subtitle: Text('基础技能 ${p.skill} · 专项技能 ${p.skills.entries.map((e) => '${e.key}:${e.value}').join(' / ')} · 精力 ${p.energy}/10 · 等级 ${p.level} · 经验 ${p.experience}'),
        trailing: IconButton(
          tooltip: '编辑技能',
          icon: const Icon(Icons.tune),
          onPressed: _busy ? null : () => _editPersonSkills(p),
        ),
      )),
      const Divider(),
      const Text('家庭与土地税册'),
      ...state.households.map((h) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${h.id} · ${h.regionId} · 人口 ${h.population}'), subtitle: Text('口粮 ${h.grain} 石 · 耕地 ${h.farmland} 亩 · 税率 ${h.taxRate}% · 土地权属 ${h.ownerId} · 年龄结构 ${h.childCount}/${h.adultCount}/${h.elderCount}'))),
      const Divider(),
      const Text('地区市场与财政'),
      ...state.regions.map((r) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${r.name} · 粮价 ${r.price} 两/石'), subtitle: Text('田间 ${r.fieldGrain} · 仓廪 ${r.warehouse}/${r.capacity} · 市场 ${r.market} · 财政 ${r.treasury} · 秩序 ${r.order} · 需求系数 ${r.demandBonus}'))),
      const Divider(),
      const Text('任务队列'),
      if (state.tasks.isEmpty) const Text('暂无待执行任务') else ...state.tasks.map((t) => Text('${t.id} · ${t.action.name} · 人员 ${t.actorIds.join(',')} · ${t.travelDays > 0 ? '途中剩余 ${t.travelDays} 日' : '待执行'} · 优先级 ${t.priority} · 前置 ${t.dependsOn.join(',')}')) ,
      Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.harvest, SocietyRole.farmer, householdId: 'house_a', priority: 5), child: const Text('排入收获')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.store, SocietyRole.farmer, householdId: 'house_a', priority: 4, dependsOn: state.tasks.where((t) => t.action == SocietyAction.harvest && t.householdId == 'house_a').map((t) => t.id).toList()), child: const Text('排入入仓')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.transport, SocietyRole.carrier, targetRegionId: 'harbor', amount: 10, priority: 3), child: const Text('排入运输')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.trade, SocietyRole.merchant, regionId: 'harbor', amount: 8, priority: 2), child: const Text('排入贸易')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.assessTax, SocietyRole.official, householdId: 'house_b', priority: 1), child: const Text('排入征税')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.migrate, SocietyRole.official, householdId: 'house_b', targetRegionId: 'harbor', priority: 1), child: const Text('排入迁徙')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.splitHousehold, SocietyRole.official, householdId: 'house_a', amount: 2, priority: 2), child: const Text('家庭分化')),
        OutlinedButton(
          onPressed: _busy ? null : () => _scheduleSocietyTask(
            SocietyAction.trainSkill,
            SocietyRole.official,
            priority: 6,
            trainingSkill: SocietySkill.agriculture,
          ),
          child: const Text('导师训练农学'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _scheduleSocietyTask(
            SocietyAction.trainSkill,
            SocietyRole.official,
            priority: 6,
            trainingSkill: SocietySkill.construction,
          ),
          child: const Text('导师训练营造'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _scheduleSocietyTask(
            SocietyAction.trainSkill,
            SocietyRole.official,
            priority: 6,
            trainingSkill: SocietySkill.medicine,
          ),
          child: const Text('导师训练医理'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _scheduleSocietyTask(
            SocietyAction.trainSkill,
            SocietyRole.official,
            priority: 6,
            trainingSkill: SocietySkill.anatomy,
          ),
          child: const Text('导师训练解剖'),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => _scheduleSocietyTask(
            SocietyAction.trainSkill,
            SocietyRole.official,
            priority: 6,
            trainingSkill: SocietySkill.herbalism,
          ),
          child: const Text('导师训练本草'),
        ),
      ]),
      const SizedBox(height: 8),
      SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _advanceSocietyDay, child: const Text('推进社会运行一日'))),
      Text(_societyMessage, style: const TextStyle(color: Colors.white70)),
      const Text('说明：这是可操作的模拟面板；人口迁徙、家庭分化和土地转让规则已进入内核，具体政策与完整人口年龄结构仍在扩展。', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ])));
  }

  Widget _metric(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );

  Widget _actionButton(String title, String detail, ValleyActionType action) => Card(
        child: ListTile(
          title: Text(title),
          subtitle: Text(detail),
          trailing: const Icon(Icons.chevron_right),
          enabled: !_busy,
          onTap: _busy ? null : () => _act(action),
        ),
      );
}


class _WorldMapPainter extends CustomPainter {
  const _WorldMapPainter(this.map);

  final WorldMapState map;

  @override
  void paint(Canvas canvas, Size size) {
    if (map.nodes.isEmpty) {
      final label = TextPainter(
        text: const TextSpan(
          text: '当前存档尚未配置地图拓扑',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      label.paint(canvas, Offset(12, size.height / 2 - label.height / 2));
      return;
    }

    const padding = 28.0;
    final usableWidth = size.width - padding * 2;
    final usableHeight = size.height - padding * 2;
    Offset point(WorldMapNode node) => Offset(
      padding + node.x / map.width * usableWidth,
      padding + node.y / map.height * usableHeight,
    );
    final nodesByRegion = {
      for (final node in map.nodes) node.regionId: node,
    };

    for (final route in map.routes) {
      final from = nodesByRegion[route.fromRegionId];
      final to = nodesByRegion[route.toRegionId];
      if (from == null || to == null) continue;
      final start = point(from);
      final end = point(to);
      final roadPaint = Paint()
        ..color = !route.enabled
            ? Colors.grey.withValues(alpha: 0.35)
            : route.danger >= 25
                ? Colors.deepOrangeAccent.withValues(alpha: 0.75)
                : route.roadLevel >= 2
                    ? Colors.lightBlueAccent.withValues(alpha: 0.85)
                    : Colors.white54
        ..strokeWidth = 1.5 + route.roadLevel
        ..style = PaintingStyle.stroke;
      canvas.drawLine(start, end, roadPaint);
      final middle = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
      final distanceText = TextPainter(
        text: TextSpan(
          text: route.distance.toString(),
          style: const TextStyle(color: Colors.white70, fontSize: 9),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      distanceText.paint(canvas, middle + const Offset(2, -10));
    }

    for (final node in map.nodes) {
      final center = point(node);
      final fill = Paint()
        ..color = node.terrain == WorldTerrain.mountain
            ? Colors.brown.shade300
            : node.terrain == WorldTerrain.coast
                ? Colors.lightBlue.shade300
                : node.terrain == WorldTerrain.forest
                    ? Colors.green.shade300
                    : node.terrain == WorldTerrain.marsh
                        ? Colors.teal.shade200
                        : Colors.amber.shade200;
      canvas.drawCircle(center, 7, fill);
      canvas.drawCircle(
        center,
        9,
        Paint()
          ..color = Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final label = TextPainter(
        text: TextSpan(
          text: node.name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
            shadows: [Shadow(color: Colors.black, blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 76);
      final labelX = (center.dx - label.width / 2)
          .clamp(0.0, size.width - label.width);
      final labelY = (center.dy + 11)
          .clamp(0.0, size.height - label.height);
      label.paint(canvas, Offset(labelX, labelY));
    }
  }

  @override
  bool shouldRepaint(covariant _WorldMapPainter oldDelegate) =>
      oldDelegate.map != map;
}
