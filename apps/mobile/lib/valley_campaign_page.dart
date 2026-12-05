import 'package:flutter/material.dart';

import 'domain/core_game_repository.dart';
import 'domain/valley_world_engine.dart';
import 'domain/society_simulation.dart';
import 'domain/society_construction.dart';
import 'domain/world_transaction_engine.dart';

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
      if (integrated.land.isEmpty && integrated.stocks.isEmpty) {
        integrated = _initialIntegratedWorld(state, society);
        await _repository.saveIntegratedWorldState(integrated);
      } else {
        society = integrated.society;
      }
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
          .allocateSkills({SocietySkill.medicine.name: 3, SocietySkill.governance.name: 2}),
      SocietyPerson(id: 'artisan_1', name: '匠人·梁', role: SocietyRole.official)
          .allocateSkills({SocietySkill.craftsmanship.name: 3, SocietySkill.construction.name: 2}),
      SocietyPerson(id: 'guard_1', name: '守备·陆', role: SocietyRole.official)
          .allocateSkills({SocietySkill.fortification.name: 3, SocietySkill.tactics.name: 2}),
    ],
    households: [
      SocietyHousehold(id: 'house_a', regionId: 'river', population: 60, grain: 240, farmland: 3, taxRate: 10, lastHarvestDay: valley.lastHarvestDay, lastTaxDay: valley.lastTaxDay, ownerId: 'house_a', childCount: 18, adultCount: 36, elderCount: 6),
      SocietyHousehold(id: 'house_b', regionId: 'river', population: 40, grain: 160, farmland: 2, taxRate: 15, lastHarvestDay: valley.lastHarvestDay, lastTaxDay: valley.lastTaxDay, ownerId: 'house_b', childCount: 12, adultCount: 24, elderCount: 4),
    ],
    regions: [
      SocietyRegion(id: 'river', name: '河谷州', warehouse: valley.grain, capacity: valley.granaryCapacity, market: valley.marketGrain, fieldGrain: valley.fieldGrain, basePrice: valley.grainPrice, price: valley.grainPrice, treasury: valley.treasury, order: valley.order, demandBonus: 8),
      SocietyRegion(id: 'harbor', name: '东港', warehouse: 20, capacity: 160, market: 5, basePrice: 14, price: 14, transportCost: 3, demandBonus: 16),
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
    stocks: const [
      WorldResourceStock(
        regionId: 'river',
        items: {'timber': 400, 'stone': 600, 'iron': 300, 'herbs': 120},
      ),
      WorldResourceStock(
        regionId: 'harbor',
        items: {'timber': 100, 'stone': 100, 'iron': 60, 'herbs': 40},
      ),
    ],
    health: const [
      WorldHealthRecord(householdId: 'house_a', sanitation: 55, nutrition: 70),
      WorldHealthRecord(householdId: 'house_b', sanitation: 45, nutrition: 65),
    ],
    contractors: const [
      WorldContractor(
        id: 'builders-guild',
        regionId: 'river',
        name: '河谷营造行会',
        skills: {
          'construction': 20,
          'fortification': 15,
          'engineering': 12,
          'governance': 10,
          'craftsmanship': 10,
          'medicine': 5,
          'agriculture': 5,
          'commerce': 5,
          'logistics': 5,
          'tactics': 8,
        },
        availableLabor: 60,
        reputation: 75,
      ),
    ],
  );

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

  Future<void> _advanceSocietyDay() async {
    final valley = _state;
    final society = _society;
    if (_busy || valley == null || society == null) return;
    setState(() => _busy = true);
    try {
      final tickId = 'world-day-${valley.day}-${DateTime.now().toUtc().microsecondsSinceEpoch}';
      final result = await _repository.settleWorldTick(
        tickId: tickId,
        action: ValleyActionType.rest,
        actorId: valley.actorId,
        initialSocietyState: society,
        initialIntegratedState: _integratedWorld,
      );
      if (!mounted) return;
      setState(() {
        _state = result.valley.state;
        _society = result.society.state;
        _integratedWorld = result.integrated ?? _integratedWorld;
        _ledger = result.ledger;
        _events = result.events;
        _message = result.valley.summary;
        _societyMessage = result.society.summaries.isEmpty
            ? '统一世界日结算完成'
            : result.society.summaries.join('；');
      });
    } catch (error) {
      if (mounted) setState(() => _societyMessage = '世界日结算整体回滚：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _lesson {
    switch (_state?.tutorialStep ?? 0) {
      case 0:
        return '第一课：观察田间、仓廪、市场、官库与主事人物。';
      case 1:
        return '第二课：人物组织生产，收获先进入田间库存，不会凭空直接变成官仓粮食。';
      case 2:
        return '第三课：入仓受仓储容量限制。仓满时必须先扩建仓廪或安排运输。';
      case 3:
        return '第四课：运输把仓廪粮食转到市场，并产生明确运费。';
      case 4:
        return '第五课：贸易只能出售市场库存，收入进入官库；税粮来自人口征收。';
      case 5:
        return '第六课：赈济同时消耗官库资金和仓廪粮食，改善地方秩序。';
      default:
        return '基础经济引导已完成。后续社会系统将在同一时间、人物行动和资源账本上扩展。';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: const Text('史海长河 · 河谷州')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : state == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_message),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('第一章 · 丰年与仓廪',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('原创历史模拟切片 · 生产、仓储、运输、贸易、税收与赈济联动'),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('河谷州 · 第${state.day}日',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            _metric('主事人物', state.actorName),
                            _metric('身份 / 技能', '${state.actorRole} / ${state.actorSkill}'),
                            _metric('行动精力', '${state.actorEnergy} / 10'),
                            _metric('人口', '${state.population}'),
                            _metric('田间待收粮', '${state.fieldGrain} 石'),
                            _metric('仓廪库存', '${state.grain} / ${state.granaryCapacity} 石'),
                            _metric('市场待售粮', '${state.marketGrain} 石'),
                            _metric('运输能力', '${state.transportCapacity} 石 / 日'),
                            _metric('官库资金', '${state.treasury} 两'),
                            _metric('粮食市价', '${state.grainPrice} 两 / 石'),
                            _metric('地方秩序', '${state.order} / 100'),
                          ],
                        ),
                      ),
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('新手互动引导',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            Text(_lesson),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(value: state.tutorialStep / 6),
                            Text('已完成操作阶段：${state.tutorialStep} / 6'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text('人物行动', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _actionButton('组织生产', '根据耕地规模和人物技能形成田间收获', ValleyActionType.harvest),
                    _actionButton('粮食入仓', '将田间余粮转入仓廪，受仓储容量限制', ValleyActionType.store),
                    _actionButton('修建仓廪', '消耗 20 两，仓储上限增加 50 石', ValleyActionType.buildGranary),
                    _actionButton('安排运输', '将仓廪粮食运至市场，按运输量支付运费', ValleyActionType.transport),
                    _actionButton('开放粮食贸易', '出售已运抵市场的全部粮食，收入进入官库', ValleyActionType.openTrade),
                    _actionButton('征收税粮', '按人口规模征收税粮；仓储不足时不能征收', ValleyActionType.collectTax),
                    _actionButton('拨粮赈济', '消耗 10 石粮食与 15 两资金，改善地方秩序', ValleyActionType.relief),
                    _actionButton('休整一日', '推进一天，恢复 5 点行动精力', ValleyActionType.rest),
                    const SizedBox(height: 12),
                    Card(child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_message),
                    )),
                    const SizedBox(height: 16),
                    _buildIntegratedWorldPanel(),
                    const SizedBox(height: 12),
                    _buildSocietyPanel(),
                    const SizedBox(height: 12),
                    const Text('资源账本', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    if (_ledger.isEmpty)
                      const Text('尚无资源变动。')
                    else
                      ..._ledger.reversed.take(16).map((row) => ListTile(
                        dense: true,
                        title: Text('${row['resource']}  ${(row['delta'] as int) > 0 ? '+' : ''}${row['delta']}'),
                        subtitle: Text('第${row['day']}日 · ${row['actor_id']} · ${row['action_id']}'),
                      )),
                    const SizedBox(height: 12),
                    const Text('世界事件记录', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    if (_events.isEmpty)
                      const Text('尚未发生事件。')
                    else
                      ..._events.reversed.take(10).map((row) => ListTile(
                        dense: true,
                        title: Text('第${row['day']}日 · ${row['event_type']} · ${row['actor_id']}'),
                        subtitle: Text(row['payload'].toString()),
                      )),
                    const SizedBox(height: 16),
                    const Text(
                      '规则边界：人物技能、任务、土地、建设、健康、市场和财政均通过统一世界事务协调。失败事务整体回滚；委托执行不能绕过土地、材料、劳动力、技能和授权条件。',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ],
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
            Text('地块：${world.land.length} · 建筑：${world.buildings.length} · 在建工程：${world.projects.length} · 承包方：${world.contractors.length}'),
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
                title: Text(proposal.intent.buildingType!.name),
                subtitle: Text(proposal.rationale +
                    (proposal.intent.delegated ? ' · 委托：${proposal.intent.contractorId}' : ' · 自建')),
                trailing: TextButton(
                  onPressed: _busy ? null : () => _approveWorldPlan(proposal),
                  child: const Text('批准'),
                ),
              )),
            const Divider(),
            const Text('土地与地力', style: TextStyle(fontWeight: FontWeight.bold)),
            ...world.land.take(8).map((parcel) => Text(
              '${parcel.id} · ${parcel.use.name} · 面积 ${parcel.area} · 地力 ${parcel.quality} · 权利人 ${parcel.ownerId}',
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

  Future<void> _advanceSocietyDay() => _act(ValleyActionType.advanceDay);

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(
        title: const Text('万道长生 · 河谷州'),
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
                      _actionButton('收获粮食', '按季节、天气和人物能力结算田间收获', ValleyActionType.harvest),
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
      const Text('河谷州社会运行面板', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
      if (state.tasks.isEmpty) const Text('暂无待执行任务') else ...state.tasks.map((t) => Text('${t.id} · ${t.action.name} · 人员 ${t.actorIds.join(',')} · 优先级 ${t.priority} · 前置 ${t.dependsOn.join(',')}')) ,
      Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.harvest, SocietyRole.farmer, householdId: 'house_a', priority: 5), child: const Text('排入收获')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.store, SocietyRole.farmer, householdId: 'house_a', priority: 4, dependsOn: state.tasks.where((t) => t.action == SocietyAction.harvest && t.householdId == 'house_a').map((t) => t.id).toList()), child: const Text('排入入仓')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.transport, SocietyRole.carrier, targetRegionId: 'harbor', amount: 10, priority: 3), child: const Text('排入运输')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.trade, SocietyRole.merchant, regionId: 'harbor', amount: 8, priority: 2), child: const Text('排入贸易')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.assessTax, SocietyRole.official, householdId: 'house_b', priority: 1), child: const Text('排入征税')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.migrate, SocietyRole.official, householdId: 'house_b', targetRegionId: 'harbor', priority: 1), child: const Text('排入迁徙')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.splitHousehold, SocietyRole.official, householdId: 'house_a', amount: 2, priority: 2), child: const Text('家庭分化')),
        OutlinedButton(onPressed: _busy ? null : () => _scheduleSocietyTask(SocietyAction.transferLand, SocietyRole.official, householdId: 'house_a', targetRegionId: 'house_b', amount: 1, priority: 2), child: const Text('转让土地')),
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
