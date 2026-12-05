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
