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
  });

  final String id;
  final String name;
  final int seed;
  final String ecology;
  final List<String> resources;
  final int danger;
  final DungeonDisposition disposition;
  final List<String> parentIds;

  Map<String, Object?> toJson() => {\n        'id': id, 'name': name, 'seed': seed, 'ecology': ecology,\n        'resources': resources, 'danger': danger,\n        'disposition': disposition.name, 'parentIds': parentIds,\n      };\n\n  factory Dungeon.fromJson(Map<String, Object?> json) => Dungeon(\n        id: json['id']! as String, name: json['name']! as String,\n        seed: json['seed'] as int? ?? 0, ecology: json['ecology']! as String,\n        resources: (json['resources'] as List? ?? const []).cast<String>(),\n        danger: json['danger'] as int? ?? 1,\n        disposition: DungeonDisposition.values.firstWhere(\n          (value) => value.name == json['disposition'],\n          orElse: () => DungeonDisposition.unexplored,\n        ),\n        parentIds: (json['parentIds'] as List? ?? const []).cast<String>(),\n      );\n\n  Dungeon copyWith({DungeonDisposition? disposition}) => Dungeon(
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
