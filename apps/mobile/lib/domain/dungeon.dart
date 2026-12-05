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
  })  : assert(id != ''),
        assert(name != ''),
        assert(ecology != ''),
        assert(danger >= 1 && danger <= 10);

  final String id;
  final String name;
  final int seed;
  final String ecology;
  final List<String> resources;
  final int danger;
  final DungeonDisposition disposition;
  final List<String> parentIds;

  Map<String, Object?> toJson() => {
        'id': id, 'name': name, 'seed': seed, 'ecology': ecology,
        'resources': resources, 'danger': danger,
        'disposition': disposition.name, 'parentIds': parentIds,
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
      );

  Dungeon copyWith({DungeonDisposition? disposition}) => Dungeon(
        id: id,
        name: name,
        seed: seed,
        ecology: ecology,
        resources: resources,
        danger: danger,
        disposition: disposition ?? this.disposition,
        parentIds: parentIds,
      );
}
