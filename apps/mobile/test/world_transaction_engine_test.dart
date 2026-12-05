import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/society_construction.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';
import 'package:wandao_changsheng/domain/world_transaction_engine.dart';
import 'package:wandao_changsheng/domain/world_map.dart';

void main() {
  const engine = WorldTransactionEngine();

  test('land ownership, use and quality control agricultural production', () {
    IntegratedWorldState make(int quality) => IntegratedWorldState(
      society: const SocietyWorldState(
        day: 90,
        people: [SocietyPerson(id: 'farmer', name: '农户', role: SocietyRole.farmer)],
        households: [
          SocietyHousehold(id: 'family', regionId: 'river', grain: 100),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
        tasks: [
          SocietyTask(
            id: 'harvest',
            action: SocietyAction.harvest,
            actorIds: ['farmer'],
            regionId: 'river',
            householdId: 'family',
          ),
        ],
      ),
      land: [
        WorldLandParcel(
          id: 'field',
          regionId: 'river',
          area: 2,
          quality: quality,
          ownerId: 'family',
          use: WorldLandUse.farmland,
        ),
      ],
    );

    final fertile = engine.execute(
      initial: make(100),
      transactionId: 'fertile-harvest',
      intents: const [],
    ).state.society.households.single.grain;
    final poor = engine.execute(
      initial: make(25),
      transactionId: 'poor-harvest',
      intents: const [],
    ).state.society.households.single.grain;
    expect(fertile, greaterThan(poor));

    final nonFarm = IntegratedWorldState(
      society: const SocietyWorldState(
        day: 90,
        people: [SocietyPerson(id: 'farmer', name: '农户', role: SocietyRole.farmer)],
        households: [SocietyHousehold(id: 'family', regionId: 'river', grain: 100)],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
        tasks: [
          SocietyTask(id: 'harvest', action: SocietyAction.harvest,
            actorIds: ['farmer'], regionId: 'river', householdId: 'family'),
        ],
      ),
      land: [
        const WorldLandParcel(
          id: 'plot', regionId: 'river', area: 2, quality: 90,
          ownerId: 'family', use: WorldLandUse.residential,
        ),
      ],
    );
    final noHarvest = engine.execute(
      initial: nonFarm,
      transactionId: 'residential-harvest',
      intents: const [],
    ).state;
    expect(noHarvest.society.households.single.grain, 95);
    expect(noHarvest.society.completedTaskIds, isNot(contains('harvest')));
  });

  test('self construction reserves land and commits material and treasury costs atomically', () {
    final builder = const SocietyPerson(
      id: 'builder', name: '工匠', role: SocietyRole.official,
    ).allocateSkills({SocietySkill.construction.name: 3});
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          builder,
          const SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          const SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        households: const [
          SocietyHousehold(id: 'family', regionId: 'river', population: 10, grain: 100),
        ],
        regions: const [
          SocietyRegion(id: 'river', name: '河谷', treasury: 100),
        ],
      ),
      land: const [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 70,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'build-granary',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'start-granary',
          type: WorldIntentType.startConstruction,
          regionId: 'river',
          requesterId: 'player',
          actorIds: ['builder', 'worker-2', 'worker-3'],
          projectId: 'granary-project',
          parcelId: 'site',
          buildingType: SocietyBuildingType.granary,
        ),
      ],
    ).state;
    expect(result.projects.single.landParcelId, 'site');
    expect(result.land.single.use, WorldLandUse.constructionSite);
    expect(result.land.single.reservedByProjectId, 'granary-project');
    expect(result.society.regions.single.treasury, 90);
    expect(result.stocks.single.items['timber'], 0);
    expect(result.stocks.single.items['stone'], 0);
    expect(initial.society.regions.single.treasury, 100);
    expect(initial.land.single.use, WorldLandUse.wilderness);
  });

  test('failed construction leaves the original state untouched', () {
    final builder = const SocietyPerson(
      id: 'builder', name: '工匠', role: SocietyRole.official,
    ).allocateSkills({SocietySkill.construction.name: 3});
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          builder,
          const SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          const SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        regions: const [SocietyRegion(id: 'river', name: '河谷', treasury: 100)],
      ),
      land: const [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 70,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 1, 'stone': 0}),
      ],
    );
    expect(
      () => engine.execute(
        initial: initial,
        transactionId: 'failed-build',
        advanceDay: false,
        intents: const [
          WorldIntent(
            id: 'start-granary',
            type: WorldIntentType.startConstruction,
            regionId: 'river',
            requesterId: 'player',
            actorIds: ['builder', 'worker-2', 'worker-3'],
            projectId: 'granary-project',
            parcelId: 'site',
            buildingType: SocietyBuildingType.granary,
          ),
        ],
      ),
      throwsA(isA<StateError>()),
    );
    expect(initial.society.regions.single.treasury, 100);
    expect(initial.land.single.use, WorldLandUse.wilderness);
    expect(initial.projects, isEmpty);
  });

  test('task scheduling and manual skill allocation are world transaction intents', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'p1', name: '工匠', role: SocietyRole.official),
          SocietyPerson(id: 'p2', name: '学徒', role: SocietyRole.farmer),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
    );
    final allocated = engine.execute(
      initial: initial,
      transactionId: 'allocate-skill',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'allocate-p1',
          type: WorldIntentType.allocatePersonSkills,
          regionId: 'river',
          actorIds: ['p1'],
          personId: 'p1',
          skillAllocation: {'construction': 3, 'governance': 2},
        ),
      ],
    ).state;
    expect(allocated.society.people.first.skillRank(SocietySkill.construction), 3);

    final scheduled = engine.execute(
      initial: allocated,
      transactionId: 'schedule-task',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'schedule-training',
          type: WorldIntentType.scheduleSocietyTask,
          regionId: 'river',
          actorIds: ['p1', 'p2'],
          societyTask: SocietyTask(
            id: 'training-1',
            action: SocietyAction.trainSkill,
            actorIds: ['p1', 'p2'],
            regionId: 'river',
            trainingSkill: SocietySkill.construction,
          ),
        ),
      ],
    ).state;
    expect(scheduled.society.tasks.single.id, 'training-1');
  });

  test('training is deferred until a suitable academy or workshop exists', () {
    final mentor = const SocietyPerson(
      id: 'mentor', name: '导师', role: SocietyRole.official,
    ).allocateSkills({SocietySkill.agriculture.name: 3});
    const learner = SocietyPerson(id: 'learner', name: '学徒', role: SocietyRole.farmer);
    IntegratedWorldState make(List<SocietyBuilding> buildings) => IntegratedWorldState(
      society: SocietyWorldState(
        people: [mentor, learner],
        regions: const [SocietyRegion(id: 'river', name: '河谷', treasury: 20)],
        tasks: const [
          SocietyTask(
            id: 'agri-training',
            action: SocietyAction.trainSkill,
            actorIds: ['mentor', 'learner'],
            regionId: 'river',
            trainingSkill: SocietySkill.agriculture,
          ),
        ],
      ),
      buildings: buildings,
    );

    final blocked = engine.execute(
      initial: make(const []),
      transactionId: 'training-blocked',
      intents: const [],
    ).state;
    expect(blocked.society.people.firstWhere((person) => person.id == 'learner').skillRank(SocietySkill.agriculture), 0);
    expect(blocked.society.tasks.map((task) => task.id), contains('agri-training'));

    final trained = engine.execute(
      initial: make(const [
        SocietyBuilding(
          id: 'academy', regionId: 'river',
          type: SocietyBuildingType.academy,
        ),
      ]),
      transactionId: 'training-enabled',
      intents: const [],
    ).state;
    expect(trained.society.people.firstWhere((person) => person.id == 'learner').skillRank(SocietySkill.agriculture), 1);
    expect(trained.society.completedTaskIds, contains('agri-training'));
  });

  test('disease burden affects health, population and regional labor capacity', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', population: 100,
            grain: 500, childCount: 20, adultCount: 60, elderCount: 20,
          ),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      health: [
        WorldHealthRecord(
          householdId: 'family',
          diseaseBurden: 95,
          sanitation: 10,
          nutrition: 70,
        ),
      ],
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'disease-tick',
      intents: const [],
    ).state;
    expect(result.society.households.single.population, lessThan(100));
    expect(result.health.single.diseaseBurden, greaterThanOrEqualTo(80));
    expect(const WorldTransactionEngine().laborByRegion(result).single.availableLabor,
        lessThan(60));
    expect(result.events.any((event) => event.type == 'disease_mortality'), isTrue);
  });

  test('infirmary combines medicine and public health knowledge to reduce disease burden', () {
    final doctor = const SocietyPerson(
      id: 'doctor', name: '医者', role: SocietyRole.official,
    ).allocateSkills({
      SocietySkill.medicine.name: 3,
      SocietySkill.publicHealth.name: 2,
    });
    IntegratedWorldState make(bool hasInfirmary) => IntegratedWorldState(
      society: SocietyWorldState(
        people: [doctor],
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', population: 10,
            adultCount: 10, grain: 100,
          ),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      buildings: hasInfirmary
          ? const [
              SocietyBuilding(
                id: 'clinic', regionId: 'river',
                type: SocietyBuildingType.infirmary,
              ),
            ]
          : const [],
      health: const [
        WorldHealthRecord(
          householdId: 'family',
          diseaseBurden: 50,
          sanitation: 40,
          nutrition: 70,
        ),
      ],
    );
    final untreated = engine.execute(
      initial: make(false),
      transactionId: 'no-clinic',
      intents: const [],
    ).state.health.single;
    final treated = engine.execute(
      initial: make(true),
      transactionId: 'clinic-care',
      intents: const [],
    ).state.health.single;
    expect(treated.diseaseBurden, lessThan(untreated.diseaseBurden));
    expect(treated.sanitation, greaterThan(untreated.sanitation));
  });

  test('automatic planner proposes a qualified delegated granary and requires approval', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', population: 30, grain: 100,
          ),
        ],
        regions: [
          SocietyRegion(
            id: 'river', name: '河谷', warehouse: 10, capacity: 20,
            treasury: 100,
          ),
        ],
      ),
      land: [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 60,
          ownerId: 'player', use: WorldLandUse.wilderness,
          title: WorldLandTitle.crown,
        ),
      ],
      stocks: [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
      contractors: [
        WorldContractor(
          id: 'guild', regionId: 'river', name: '营造行会',
          skills: {'construction': 3}, availableLabor: 6,
        ),
      ],
    );
    final proposals = const WorldAutoPlanner().propose(
      state,
      requesterId: 'player',
    );
    expect(proposals, hasLength(1));
    expect(proposals.single.intent.buildingType, SocietyBuildingType.granary);
    expect(proposals.single.intent.delegated, isTrue);
    final result = const WorldAutoPlanner().executeApproved(
      state: state,
      transactionId: 'approved-granary',
      proposals: proposals,
      approvedPlanIds: {proposals.single.id},
    );
    expect(result.state.projects.single.delegated, isTrue);
    expect(result.state.society.regions.single.treasury, 94);
    expect(result.state.projects.single.contractTotal, 20);
    expect(result.state.projects.single.contractPaid, 6);
    expect(result.state.land.single.reservedByProjectId, result.state.projects.single.id);
  });

  test('strategic frontier receives a supply-base proposal before warehouse pressure', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        households: [
          SocietyHousehold(
            id: 'frontier-family', regionId: 'frontier', population: 18, grain: 60,
          ),
        ],
        regions: [
          SocietyRegion(
            id: 'frontier', name: '边疆屯垦', warehouse: 30,
            capacity: 150, treasury: 40, order: 38,
          ),
        ],
      ),
      land: [
        WorldLandParcel(
          id: 'frontier-site', regionId: 'frontier', area: 20,
          quality: 45, ownerId: 'player', use: WorldLandUse.wilderness,
          title: WorldLandTitle.crown,
        ),
      ],
      map: WorldMapState(
        nodes: [
          WorldMapNode(
            id: 'frontier-node', regionId: 'frontier', name: '边疆屯垦',
            x: 10, y: 90, strategicValue: 90,
          ),
        ],
      ),
      stocks: [
        WorldResourceStock(regionId: 'frontier', items: {'timber': 20, 'stone': 10}),
      ],
      contractors: [
        WorldContractor(
          id: 'frontier-builders', regionId: 'frontier', name: '边军营造队',
          skills: {'construction': 3}, availableLabor: 6,
        ),
      ],
    );
    final proposals = const WorldAutoPlanner().propose(
      state,
      requesterId: 'player',
    );
    expect(proposals, hasLength(1));
    expect(proposals.single.intent.buildingType, SocietyBuildingType.granary);
    expect(proposals.single.intent.delegated, isTrue);
  });

  test('planner exposes both self-build and delegated options when both are viable', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'builder', name: '工匠', role: SocietyRole.official,
            skills: {'construction': 3}),
          SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        households: [
          SocietyHousehold(id: 'family', regionId: 'river', population: 30),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷', warehouse: 10, capacity: 20, treasury: 100),
        ],
      ),
      land: [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 60,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      stocks: [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
      contractors: [
        WorldContractor(
          id: 'guild', regionId: 'river', name: '营造行会',
          skills: {'construction': 3}, availableLabor: 6,
        ),
      ],
    );
    final proposals = const WorldAutoPlanner().propose(
      state,
      requesterId: 'player',
    );
    expect(proposals, hasLength(2));
    expect(proposals.map((proposal) => proposal.intent.delegated).toSet(),
        containsAll([true, false]));
    expect(
      () => const WorldAutoPlanner().executeApproved(
        state: state,
        transactionId: 'conflicting-plans',
        proposals: proposals,
        approvedPlanIds: proposals.map((proposal) => proposal.id).toSet(),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('automatic building maintenance proposes repairs and demand-driven upgrades without new land', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(
            id: 'builder', name: '工匠', role: SocietyRole.official,
            skills: {'construction': 5},
          ),
          SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', population: 20,
            adultCount: 20, grain: 100,
          ),
        ],
        regions: [
          SocietyRegion(
            id: 'river', name: '河谷', warehouse: 10,
            capacity: 20, treasury: 100,
          ),
        ],
      ),
      buildings: [
        SocietyBuilding(
          id: 'granary-1', regionId: 'river',
          type: SocietyBuildingType.granary, condition: 40,
        ),
      ],
      stocks: [
        WorldResourceStock(regionId: 'river', items: {'timber': 50, 'stone': 50}),
      ],
    );
    final proposals = const WorldAutoPlanner().propose(
      state,
      requesterId: 'player',
    );
    expect(proposals.map((proposal) => proposal.intent.type),
        containsAll([WorldIntentType.repairBuilding, WorldIntentType.upgradeBuilding]));
  });

  test('active construction reserves local workforce and creates market demand', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'builder', name: '工匠', role: SocietyRole.official,
            skills: { 'construction': 3 }),
          SocietyPerson(id: 'worker-2', name: '劳工乙', role: SocietyRole.farmer),
          SocietyPerson(id: 'worker-3', name: '劳工丙', role: SocietyRole.carrier),
        ],
        households: [
          SocietyHousehold(
            id: 'family', regionId: 'river', population: 10,
            adultCount: 10, grain: 100,
          ),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷', treasury: 100)],
      ),
      land: [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 70,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      stocks: [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'reserved-workforce',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'start', type: WorldIntentType.startConstruction,
          regionId: 'river', requesterId: 'player',
          actorIds: ['builder', 'worker-2', 'worker-3'],
          projectId: 'granary', parcelId: 'site',
          buildingType: SocietyBuildingType.granary,
        ),
      ],
    ).state;
    expect(result.society.regions.single.constructionDemand, 1);
    expect(const WorldTransactionEngine().laborByRegion(result).single.availableLabor, 7);
  });

  test('regional fortifications reduce danger losses on mapped transport routes', () {
    IntegratedWorldState make(List<SocietyBuilding> buildings) => IntegratedWorldState(
      society: const SocietyWorldState(
        people: [
          SocietyPerson(id: 'carrier', name: '运夫', role: SocietyRole.carrier),
        ],
        regions: [
          SocietyRegion(id: 'river', name: '河谷', warehouse: 100, capacity: 200, treasury: 1000),
          SocietyRegion(id: 'harbor', name: '东港', capacity: 200),
        ],
      ),
      buildings: buildings,
      map: const WorldMapState(
        nodes: [
          WorldMapNode(id: 'river-node', regionId: 'river', name: '河谷', x: 10, y: 10),
          WorldMapNode(id: 'harbor-node', regionId: 'harbor', name: '东港', x: 80, y: 80),
        ],
        routes: [
          WorldMapRoute(
            id: 'river-harbor',
            fromRegionId: 'river',
            toRegionId: 'harbor',
            distance: 5,
            roadLevel: 1,
            danger: 40,
          ),
        ],
      ),
    );
    int deliveredAfterArrival(IntegratedWorldState initial, String id) {
      final scheduled = engine.execute(
        initial: initial,
        transactionId: '$id-schedule',
        advanceDay: false,
        intents: const [
          WorldIntent(
            id: 'schedule-$id',
            type: WorldIntentType.scheduleSocietyTask,
            regionId: 'river',
            actorIds: ['carrier'],
            societyTask: SocietyTask(
              id: 'transport-$id',
              action: SocietyAction.transport,
              actorIds: ['carrier'],
              regionId: 'river',
              targetRegionId: 'harbor',
              amount: 10,
            ),
          ),
        ],
      ).state;
      final dayOne = engine.execute(
        initial: scheduled,
        transactionId: '$id-day-one',
        intents: const [],
        advanceDay: true,
      ).state;
      expect(dayOne.society.tasks.single.travelDays, 1);
      final dayTwo = engine.execute(
        initial: dayOne,
        transactionId: '$id-day-two',
        intents: const [],
        advanceDay: true,
      ).state;
      expect(dayTwo.society.completedTaskIds, contains('transport-$id'));
      return dayTwo.society.regions.firstWhere((region) => region.id == 'harbor').market;
    }
    final exposed = deliveredAfterArrival(make(const []), 'exposed-route');
    final fortified = deliveredAfterArrival(make(const [
      SocietyBuilding(id: 'wall', regionId: 'river', type: SocietyBuildingType.wall),
      SocietyBuilding(id: 'fortress', regionId: 'river', type: SocietyBuildingType.fortress),
      SocietyBuilding(id: 'castle', regionId: 'river', type: SocietyBuildingType.castle),
    ]), 'fortified-route');
    expect(fortified, greaterThan(exposed));
  });

  test('construction projects, land, buildings and health records round-trip', () {
    const state = IntegratedWorldState(
      society: SocietyWorldState(),
      land: [
        WorldLandParcel(
          id: 'field', regionId: 'river', area: 4, quality: 80,
          ownerId: 'family', irrigation: 40,
        ),
      ],
      buildings: [
        SocietyBuilding(
          id: 'academy', regionId: 'river',
          type: SocietyBuildingType.academy, level: 2,
        ),
      ],
      projects: [
        SocietyConstructionProject(
          id: 'wall-project', regionId: 'river',
          type: SocietyBuildingType.wall, progress: 40,
          landParcelId: 'field',
        ),
      ],
      stocks: [
        WorldResourceStock(regionId: 'river', items: {'stone': 20}),
      ],
      health: [WorldHealthRecord(householdId: 'family', diseaseBurden: 25)],
      contractors: [
        WorldContractor(
          id: 'builder-co', regionId: 'river', name: '营造队',
          skills: {'construction': 10}, availableLabor: 12,
        ),
      ],
    );
    final decoded = IntegratedWorldState.fromJson(state.toJson());
    expect(decoded.toJson(), state.toJson());
  });
  test('task scheduling is a typed world intent and does not advance the day', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'farmer', name: '农户', role: SocietyRole.farmer),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
    );
    const task = SocietyTask(
      id: 'harvest-task',
      action: SocietyAction.harvest,
      actorIds: ['farmer'],
      regionId: 'river',
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'schedule-task',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'queue-harvest',
          type: WorldIntentType.scheduleSocietyTask,
          regionId: 'river',
          actorIds: ['farmer'],
          societyTask: task,
        ),
      ],
    );
    expect(result.state.society.day, initial.society.day);
    expect(result.state.society.tasks.single.id, 'harvest-task');
    expect(result.state.events.any((event) => event.type == 'task_scheduled'), isTrue);
  });

  test('skill allocation is validated and committed by the world coordinator', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'artisan', name: '匠人', role: SocietyRole.official),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'allocate-artisan-skills',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'allocate-skills',
          type: WorldIntentType.allocatePersonSkills,
          regionId: 'river',
          actorIds: ['artisan'],
          personId: 'artisan',
          skillAllocation: {
            'construction': 3,
            'craftsmanship': 2,
          },
        ),
      ],
    );
    expect(result.state.society.people.single.skillRank(SocietySkill.construction), 3);
    expect(result.state.society.people.single.skillRank(SocietySkill.craftsmanship), 2);
    expect(result.state.events.any((event) => event.type == 'person_skills_allocated'), isTrue);
  });

  test('invalid skill allocation rolls back the entire world intent batch', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [
          SocietyPerson(id: 'artisan', name: '匠人', role: SocietyRole.official),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
    );
    expect(
      () => engine.execute(
        initial: initial,
        transactionId: 'invalid-allocation',
        advanceDay: false,
        intents: const [
          WorldIntent(
            id: 'allocate-too-many-skills',
            type: WorldIntentType.allocatePersonSkills,
            regionId: 'river',
            actorIds: ['artisan'],
            personId: 'artisan',
            skillAllocation: {'construction': 10},
          ),
        ],
      ),
      throwsA(isA<StateError>()),
    );
    expect(initial.society.people.single.skills, isEmpty);
    expect(initial.events, isEmpty);
  });

  test('private land transfer changes ownership and household farmland projection together', () {
    const initial = IntegratedWorldState(
      society: SocietyWorldState(
        households: [
          SocietyHousehold(id: 'house_a', regionId: 'river', population: 10, farmland: 2),
          SocietyHousehold(id: 'house_b', regionId: 'river', population: 8, farmland: 0),
        ],
        regions: [SocietyRegion(id: 'river', name: '河谷')],
      ),
      land: [
        WorldLandParcel(
          id: 'field-a', regionId: 'river', area: 2, quality: 75,
          ownerId: 'house_a', use: WorldLandUse.farmland,
          title: WorldLandTitle.private,
        ),
      ],
    );
    final result = engine.execute(
      initial: initial,
      transactionId: 'transfer-private-field',
      advanceDay: false,
      intents: const [
        WorldIntent(
          id: 'transfer-field',
          type: WorldIntentType.transferLand,
          regionId: 'river',
          requesterId: 'house_a',
          parcelId: 'field-a',
          targetOwnerId: 'house_b',
        ),
      ],
    ).state;
    expect(result.land.single.ownerId, 'house_b');
    expect(result.society.households.firstWhere((home) => home.id == 'house_a').farmland, 0);
    expect(result.society.households.firstWhere((home) => home.id == 'house_b').farmland, 2);
    expect(initial.land.single.ownerId, 'house_a');
  });


  test('one construction causally changes treasury, labor, market and fortification order', () {
    final people = List<SocietyPerson>.generate(16, (index) {
      final person = SocietyPerson(
        id: 'worker-$index',
        name: '工人$index',
        role: SocietyRole.farmer,
      );
      if (index == 0) {
        return person.allocateSkills({'construction': 5});
      }
      if (index == 1) {
        return person.allocateSkills({
          'construction': 3,
          'engineering': 2,
        });
      }
      if (index == 2) {
        return person.allocateSkills({
        'engineering': 1,
        'governance': 2,
        });
      }
      return person;
    });
    final actorIds = List<String>.generate(16, (index) => 'worker-$index');
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: people,
        households: const [
          SocietyHousehold(
            id: 'families', regionId: 'river', population: 100,
            adultCount: 100, grain: 300,
          ),
        ],
        regions: const [
          SocietyRegion(
            id: 'river', name: '河谷', treasury: 500,
            warehouse: 0, capacity: 500, market: 0, basePrice: 10, price: 10,
          ),
        ],
      ),
      land: const [
        WorldLandParcel(
          id: 'wall-site', regionId: 'river', area: 8, quality: 60,
          ownerId: 'player', use: WorldLandUse.wilderness,
        ),
      ],
      buildings: const [
        SocietyBuilding(
          id: 'workshop', regionId: 'river',
          type: SocietyBuildingType.workshop,
        ),
      ],
      stocks: const [
        WorldResourceStock(
          regionId: 'river',
          items: {'stone': 60, 'timber': 15, 'iron': 5},
        ),
      ],
    );

    final started = engine.execute(
      initial: initial,
      transactionId: 'causal-wall-start',
      advanceDay: false,
      intents: [
        WorldIntent(
          id: 'start-wall', type: WorldIntentType.startConstruction,
          regionId: 'river', requesterId: 'player',
          actorIds: actorIds, projectId: 'wall-project',
          parcelId: 'wall-site', buildingType: SocietyBuildingType.wall,
        ),
      ],
    ).state;
    expect(started.society.regions.single.treasury, 455);
    expect(started.stocks.single.items['stone'], 0);
    expect(started.society.people.first.workload, 1);
    expect(started.society.regions.single.constructionDemand, greaterThan(0));

    final marketTick = engine.execute(
      initial: started,
      transactionId: 'causal-wall-market-tick',
      intents: const [],
      advanceDay: true,
    ).state;
    expect(marketTick.society.regions.single.price, greaterThan(10));
    expect(marketTick.society.households.single.population, 100);

    final lifecycleIntents = <WorldIntent>[
      for (var step = 0; step < 4; step++)
        WorldIntent(
          id: 'wall-advance-$step',
          type: WorldIntentType.advanceConstruction,
          regionId: 'river',
          projectId: 'wall-project',
          actorIds: actorIds,
        ),
      WorldIntent(
        id: 'wall-commission',
        type: WorldIntentType.commissionConstruction,
        regionId: 'river',
        projectId: 'wall-project',
        actorIds: actorIds,
      ),
    ];
    final completed = engine.execute(
      initial: marketTick,
      transactionId: 'causal-wall-complete',
      intents: lifecycleIntents,
      advanceDay: false,
    ).state;
    expect(completed.projects, isEmpty);
    expect(completed.buildings.any((building) =>
      building.type == SocietyBuildingType.wall), isTrue);
    expect(completed.society.regions.single.order, 63);
    expect(completed.society.people.first.workload, greaterThan(1));
  });


  test('delegated contract pays 30/30/20/20 milestones before quality acceptance', () {
    final inspector = const SocietyPerson(
      id: 'inspector', name: '验收官', role: SocietyRole.official,
    ).allocateSkills({'engineering': 3, 'governance': 2});
    final initial = IntegratedWorldState(
      society: SocietyWorldState(
        people: [inspector],
        households: const [
          SocietyHousehold(id: 'family', regionId: 'river', population: 30, grain: 100),
        ],
        regions: const [
          SocietyRegion(id: 'river', name: '河谷', treasury: 100),
        ],
      ),
      land: const [
        WorldLandParcel(
          id: 'site', regionId: 'river', area: 10, quality: 60,
          ownerId: 'player', use: WorldLandUse.wilderness,
          title: WorldLandTitle.crown,
        ),
      ],
      stocks: const [
        WorldResourceStock(regionId: 'river', items: {'timber': 20, 'stone': 10}),
      ],
      contractors: const [
        WorldContractor(
          id: 'guild', regionId: 'river', name: '营造行会',
          skills: {'construction': 3}, availableLabor: 6,
        ),
      ],
    );
    final proposal = const WorldAutoPlanner().propose(
      initial, requesterId: 'player',
    ).single;
    final started = const WorldAutoPlanner().executeApproved(
      state: initial,
      transactionId: 'contract-installments-start',
      proposals: [proposal],
      approvedPlanIds: {proposal.id},
    ).state;
    final intents = <WorldIntent>[
      for (var step = 0; step < 5; step++)
        WorldIntent(
          id: 'contract-installment-$step',
          type: WorldIntentType.advanceConstruction,
          regionId: 'river',
          projectId: started.projects.single.id,
        ),
      WorldIntent(
        id: 'contract-quality-acceptance',
        type: WorldIntentType.commissionConstruction,
        regionId: 'river',
        projectId: started.projects.single.id,
        actorIds: const ['inspector'],
      ),
    ];
    final completed = engine.execute(
      initial: started,
      transactionId: 'contract-installments-complete',
      advanceDay: false,
      intents: intents,
    ).state;
    expect(completed.projects, isEmpty);
    expect(completed.buildings.single.type, SocietyBuildingType.granary);
    expect(completed.society.regions.single.treasury, 80);
  });

}
