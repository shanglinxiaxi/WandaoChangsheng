import 'package:flutter_test/flutter_test.dart';
import 'package:wandao_changsheng/domain/society_construction.dart';
import 'package:wandao_changsheng/domain/society_simulation.dart';

void main() {
  const engine = SocietyConstructionEngine();

  SocietyConstructionContext context({
    int population = 12,
    int labor = 10,
    int treasury = 500,
    int order = 70,
    bool land = true,
    bool authorization = false,
    Map<SocietySkill, int> skills = const {
      SocietySkill.construction: 20,
      SocietySkill.engineering: 10,
      SocietySkill.governance: 10,
      SocietySkill.craftsmanship: 5,
      SocietySkill.medicine: 5,
      SocietySkill.fortification: 15,
    },
    List<SocietyBuilding> buildings = const [],
  }) => SocietyConstructionContext(
    regionId: 'river',
    population: population,
    availableLabor: labor,
    treasury: treasury,
    materials: const {
      'timber': 500,
      'stone': 500,
      'iron': 200,
      'herbs': 100,
    },
    skills: skills,
    buildings: buildings,
    order: order,
    hasLandRight: land,
    officialAuthorization: authorization,
  );

  test('building and delegated project records survive JSON round trip', () {
    const building = SocietyBuilding(
      id: 'academy-1',
      regionId: 'river',
      type: SocietyBuildingType.academy,
      level: 2,
      condition: 85,
    );
    final decodedBuilding = SocietyBuilding.fromJson(building.toJson());
    expect(decodedBuilding.toJson(), building.toJson());

    const project = SocietyConstructionProject(
      id: 'castle-contract',
      regionId: 'river',
      type: SocietyBuildingType.castle,
      progress: 45,
      delegated: true,
      contractorSkills: {
        'construction': 15,
        'fortification': 12,
        'engineering': 10,
        'governance': 8,
      },
      materialsCommitted: true,
    );
    final decodedProject = SocietyConstructionProject.fromJson(project.toJson());
    expect(decodedProject.toJson(), project.toJson());
  });

  test('self-build requires land, skilled labor, materials and treasury', () {
    final result = engine.start(
      projectId: 'granary-1',
      type: SocietyBuildingType.granary,
      context: context(),
      delegated: false,
    );
    expect(result.project.materialsCommitted, isTrue);
    expect(result.materialsAfter['timber'], 480);
    expect(result.materialsAfter['stone'], 490);
    expect(result.treasuryAfter, 490);
    expect(
      () => engine.start(
        projectId: 'no-land',
        type: SocietyBuildingType.granary,
        context: context(land: false),
        delegated: false,
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => engine.start(
        projectId: 'no-labor',
        type: SocietyBuildingType.granary,
        context: context(labor: 1),
        delegated: false,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('fortress and castle require prerequisite buildings and civic capacity', () {
    expect(
      () => engine.start(
        projectId: 'fortress-without-wall',
        type: SocietyBuildingType.fortress,
        context: context(population: 30),
        delegated: false,
      ),
      throwsA(isA<StateError>()),
    );
    final prerequisites = [
      const SocietyBuilding(id: 'workshop', regionId: 'river', type: SocietyBuildingType.workshop),
      const SocietyBuilding(id: 'academy', regionId: 'river', type: SocietyBuildingType.academy),
      const SocietyBuilding(id: 'wall', regionId: 'river', type: SocietyBuildingType.wall),
    ];
    final fortress = engine.start(
      projectId: 'fortress-1',
      type: SocietyBuildingType.fortress,
      context: context(population: 25, labor: 15, buildings: prerequisites),
      delegated: false,
    );
    expect(fortress.project.type, SocietyBuildingType.fortress);
    final castleContext = context(
      population: 60,
      labor: 30,
      buildings: [
        ...prerequisites,
        const SocietyBuilding(id: 'fortress', regionId: 'river', type: SocietyBuildingType.fortress),
      ],
    );
    final castle = engine.start(
      projectId: 'castle-1',
      type: SocietyBuildingType.castle,
      context: castleContext,
      delegated: false,
    );
    expect(castle.project.type, SocietyBuildingType.castle);
    expect(
      () => engine.start(
        projectId: 'castle-too-small',
        type: SocietyBuildingType.castle,
        context: context(population: 30, buildings: [
          ...prerequisites,
          const SocietyBuilding(id: 'fortress', regionId: 'river', type: SocietyBuildingType.fortress),
        ]),
        delegated: false,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('city construction requires fortress castle academy population and advanced skills', () {
    final prerequisites = [
      const SocietyBuilding(id: 'academy', regionId: 'river', type: SocietyBuildingType.academy),
      const SocietyBuilding(id: 'fortress', regionId: 'river', type: SocietyBuildingType.fortress),
      const SocietyBuilding(id: 'castle', regionId: 'river', type: SocietyBuildingType.castle),
    ];
    final result = engine.start(
      projectId: 'city-1',
      type: SocietyBuildingType.city,
      context: context(
        population: 120,
        order: 80,
        labor: 60,
        treasury: 2000,
        buildings: prerequisites,
        skills: const {
          SocietySkill.construction: 20,
          SocietySkill.fortification: 15,
          SocietySkill.engineering: 15,
          SocietySkill.governance: 15,
        },
      ),
      delegated: false,
    );
    expect(result.project.type, SocietyBuildingType.city);
    expect(
      () => engine.start(
        projectId: 'city-too-small',
        type: SocietyBuildingType.city,
        context: context(
          population: 80,
          order: 80,
          labor: 60,
          treasury: 2000,
          buildings: prerequisites,
          skills: const {
            SocietySkill.construction: 20,
            SocietySkill.fortification: 15,
            SocietySkill.engineering: 15,
            SocietySkill.governance: 15,
          },
        ),
        delegated: false,
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('delegated construction requires authority, qualified contractor and contract funds', () {
    expect(
      () => engine.start(
        projectId: 'delegated-no-auth',
        type: SocietyBuildingType.granary,
        context: context(),
        delegated: true,
        contractorSkills: const {SocietySkill.construction: 50},
      ),
      throwsA(isA<StateError>()),
    );
    final result = engine.start(
      projectId: 'delegated-granary',
      type: SocietyBuildingType.granary,
      context: context(authorization: true),
      delegated: true,
      contractorSkills: const {SocietySkill.construction: 3},
    );
    expect(result.project.delegated, isTrue);
    expect(result.treasuryAfter, 494);
    expect(result.project.contractTotal, 20);
    expect(result.project.contractPaid, 6);
    expect(result.materialsAfter['timber'], 500);
    expect(
      () => engine.start(
        projectId: 'delegated-unqualified',
        type: SocietyBuildingType.castle,
        context: context(authorization: true, population: 60),
        delegated: true,
        contractorSkills: const {
          SocietySkill.construction: 20,
          SocietySkill.fortification: 2,
          SocietySkill.engineering: 10,
          SocietySkill.governance: 10,
        },
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('construction advances only with labor and qualified skills', () {
    const project = SocietyConstructionProject(
      id: 'granary-project',
      regionId: 'river',
      type: SocietyBuildingType.granary,
    );
    final next = engine.advance(
      project,
      availableLabor: 6,
      workerSkills: const {SocietySkill.construction: 8},
    );
    expect(next.progress, greaterThan(0));
    expect(
      () => engine.advance(
        project,
        availableLabor: 0,
        workerSkills: const {SocietySkill.construction: 8},
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('project must reach completion and pass engineering inspection before commissioning', () {
    const project = SocietyConstructionProject(
      id: 'wall-project',
      regionId: 'river',
      type: SocietyBuildingType.wall,
      progress: 100,
    );
    final building = engine.commission(
      project,
      inspectorSkills: const {
        SocietySkill.engineering: 3,
        SocietySkill.governance: 2,
      },
    );
    expect(building.type, SocietyBuildingType.wall);
    expect(building.condition, 100);
    expect(
      () => engine.commission(
        const SocietyConstructionProject(
          id: 'unfinished',
          regionId: 'river',
          type: SocietyBuildingType.wall,
          progress: 60,
        ),
        inspectorSkills: const {
          SocietySkill.engineering: 3,
          SocietySkill.governance: 2,
        },
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('building upgrade is bounded by labor construction skill materials and treasury', () {
    const building = SocietyBuilding(
      id: 'granary-1',
      regionId: 'river',
      type: SocietyBuildingType.granary,
      level: 1,
      condition: 80,
    );
    final result = engine.upgrade(
      building,
      availableLabor: 5,
      constructionSkill: 5,
      treasury: 100,
      materials: const {'timber': 50, 'stone': 30},
    );
    expect(result.building.level, 2);
    expect(result.building.condition, 80);
    expect(result.materialsAfter['timber'], 30);
    expect(result.materialsAfter['stone'], 20);
    expect(result.treasuryAfter, 90);
    expect(engine.shouldMaintain(result.building), isFalse);
    expect(
      () => engine.upgrade(
        building,
        availableLabor: 1,
        constructionSkill: 5,
        treasury: 100,
        materials: const {'timber': 50, 'stone': 30},
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('repair restores condition while consuming real materials and treasury', () {
    const building = SocietyBuilding(
      id: 'old-wall',
      regionId: 'river',
      type: SocietyBuildingType.wall,
      condition: 40,
    );
    final result = engine.repair(
      building,
      repairSkill: 5,
      materials: const {'timber': 10, 'stone': 10},
      treasury: 20,
    );
    expect(result.building.condition, 70);
    expect(result.materialsAfter['timber'], 5);
    expect(result.materialsAfter['stone'], 5);
    expect(result.treasuryAfter, 15);
  });

  test('automatic recommendations respond to storage pressure and population security needs', () {
    final suggestions = engine.suggest(
      population: 55,
      warehouseCapacity: 10,
      dailyFoodDemand: 5,
      order: 45,
      existing: const {},
    );
    expect(suggestions, contains(SocietyBuildingType.granary));
    expect(suggestions, contains(SocietyBuildingType.academy));
    expect(suggestions, contains(SocietyBuildingType.wall));
    expect(suggestions, contains(SocietyBuildingType.fortress));
    expect(suggestions, isNot(contains(SocietyBuildingType.castle)));
  });
  test('building blueprints reserve distinct physical land footprints', () {
    const engine = SocietyConstructionEngine();
    expect(engine.quote(SocietyBuildingType.granary).minimumLandArea, 2);
    expect(engine.quote(SocietyBuildingType.workshop).minimumLandArea, 3);
    expect(engine.quote(SocietyBuildingType.academy).minimumLandArea, 4);
    expect(engine.quote(SocietyBuildingType.infirmary).minimumLandArea, 3);
    expect(engine.quote(SocietyBuildingType.wall).minimumLandArea, 5);
    expect(engine.quote(SocietyBuildingType.fortress).minimumLandArea, 12);
    expect(engine.quote(SocietyBuildingType.castle).minimumLandArea, 20);
  });

}
