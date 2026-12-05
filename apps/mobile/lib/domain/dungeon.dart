enum DungeonDisposition { unexplored, preserved, destroyed, consumed }

class Dungeon {
  const Dungeon({
    required this.id,
    required this.name,
    required this.seed,
    required this.ecology,
    required this.resources,
    required this.danger,
    this.disposition = DungeonDisposition.unexplored,
    this.parentIds = const [],
    this.entered = false,
    this.exploredStages = 0,
    this.bossDefeated = false,
    this.rewardClaimed = false,
    this.obtainedResources = const [],
    this.eventHistory = const [],
  })  : assert(id != ''),
        assert(name != ''),
        assert(ecology != ''),
        assert(danger >= 1 && danger <= 10),
        assert(exploredStages >= 0 && exploredStages <= 5);

  final String id;
  final String name;
  final int seed;
  final String ecology;
  final List<String> resources;
  final int danger;
  final DungeonDisposition disposition;
  final List<String> parentIds;
  final bool entered;
  final int exploredStages;
  final bool bossDefeated;
  final bool rewardClaimed;
  final List<String> obtainedResources;
  final List<String> eventHistory;

  Map<String, Object?> toJson() => {
        'id': id, 'name': name, 'seed': seed, 'ecology': ecology,
        'resources': resources, 'danger': danger,
        'disposition': disposition.name, 'parentIds': parentIds,
        'entered': entered, 'exploredStages': exploredStages,
        'bossDefeated': bossDefeated, 'rewardClaimed': rewardClaimed,
        'obtainedResources': obtainedResources, 'eventHistory': eventHistory,
      };

  factory Dungeon.fromJson(Map<String, Object?> json) => Dungeon(
        id: json['id']! as String, name: json['name']! as String,
        seed: json['seed'] as int? ?? 0, ecology: json['ecology']! as String,
        resources: (json['resources'] as List? ?? const []).cast<String>(),
        danger: json['danger'] as int? ?? 1,
        disposition: DungeonDisposition.values.firstWhere(
          (value) => value.name == json['disposition'],
          orElse: () => DungeonDisposition.unexplored,
        ),
        parentIds: (json['parentIds'] as List? ?? const []).cast<String>(),
        entered: json['entered'] as bool? ?? false,
        exploredStages: json['exploredStages'] as int? ?? 0,
        bossDefeated: json['bossDefeated'] as bool? ?? false,
        rewardClaimed: json['rewardClaimed'] as bool? ?? false,
        obtainedResources: (json['obtainedResources'] as List? ?? const []).cast<String>(),
        eventHistory: (json['eventHistory'] as List? ?? const []).cast<String>(),
      );

  Dungeon copyWith({DungeonDisposition? disposition, bool? entered, int? exploredStages,
    bool? bossDefeated, bool? rewardClaimed, List<String>? obtainedResources,
    List<String>? eventHistory}) => Dungeon(
        id: id,
        name: name,
        seed: seed,
        ecology: ecology,
        resources: resources,
        danger: danger,
        disposition: disposition ?? this.disposition,
        parentIds: parentIds,
        entered: entered ?? this.entered,
        exploredStages: exploredStages ?? this.exploredStages,
        bossDefeated: bossDefeated ?? this.bossDefeated,
        rewardClaimed: rewardClaimed ?? this.rewardClaimed,
        obtainedResources: obtainedResources ?? this.obtainedResources,
        eventHistory: eventHistory ?? this.eventHistory,
      );
}
