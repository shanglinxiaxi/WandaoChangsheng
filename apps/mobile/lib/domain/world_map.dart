enum WorldTerrain {
  plains,
  forest,
  hills,
  mountain,
  river,
  marsh,
  coast,
  desert,
}

class WorldMapNode {
  const WorldMapNode({
    required this.id,
    required this.regionId,
    required this.name,
    required this.x,
    required this.y,
    this.terrain = WorldTerrain.plains,
    this.elevation = 0,
    this.strategicValue = 0,
    this.resourceTags = const [],
  });

  final String id;
  final String regionId;
  final String name;
  final int x;
  final int y;
  final WorldTerrain terrain;
  final int elevation;
  final int strategicValue;
  final List<String> resourceTags;

  Map<String, Object?> toJson() => {
    'id': id,
    'regionId': regionId,
    'name': name,
    'x': x,
    'y': y,
    'terrain': terrain.name,
    'elevation': elevation,
    'strategicValue': strategicValue,
    'resourceTags': resourceTags,
  };

  factory WorldMapNode.fromJson(Map<String, dynamic> json) => WorldMapNode(
    id: json['id'] as String,
    regionId: json['regionId'] as String,
    name: json['name'] as String,
    x: json['x'] as int,
    y: json['y'] as int,
    terrain: WorldTerrain.values.byName(json['terrain'] as String? ?? 'plains'),
    elevation: json['elevation'] as int? ?? 0,
    strategicValue: json['strategicValue'] as int? ?? 0,
    resourceTags: (json['resourceTags'] as List? ?? const []).cast<String>(),
  );
}

class WorldMapRoute {
  const WorldMapRoute({
    required this.id,
    required this.fromRegionId,
    required this.toRegionId,
    required this.distance,
    this.terrain = WorldTerrain.plains,
    this.roadLevel = 0,
    this.danger = 0,
    this.toll = 0,
    this.enabled = true,
  });

  final String id;
  final String fromRegionId;
  final String toRegionId;
  final int distance;
  final WorldTerrain terrain;
  final int roadLevel;
  final int danger;
  final int toll;
  final bool enabled;

  int get terrainPenalty {
    switch (terrain) {
      case WorldTerrain.plains:
        return 0;
      case WorldTerrain.coast:
      case WorldTerrain.forest:
        return 1;
      case WorldTerrain.river:
      case WorldTerrain.desert:
        return 2;
      case WorldTerrain.hills:
      case WorldTerrain.mountain:
      case WorldTerrain.marsh:
        return 3;
    }
  }

  int get travelCost => (((distance * (4 - roadLevel) + 3) ~/ 4) +
      terrainPenalty).clamp(1, 999).toInt();

  Map<String, Object?> toJson() => {
    'id': id,
    'fromRegionId': fromRegionId,
    'toRegionId': toRegionId,
    'distance': distance,
    'terrain': terrain.name,
    'roadLevel': roadLevel,
    'danger': danger,
    'toll': toll,
    'enabled': enabled,
  };

  factory WorldMapRoute.fromJson(Map<String, dynamic> json) => WorldMapRoute(
    id: json['id'] as String,
    fromRegionId: json['fromRegionId'] as String,
    toRegionId: json['toRegionId'] as String,
    distance: json['distance'] as int,
    terrain: WorldTerrain.values.byName(json['terrain'] as String? ?? 'plains'),
    roadLevel: json['roadLevel'] as int? ?? 0,
    danger: json['danger'] as int? ?? 0,
    toll: json['toll'] as int? ?? 0,
    enabled: json['enabled'] as bool? ?? true,
  );
}

class WorldRouteQuote {
  const WorldRouteQuote({
    required this.distance,
    required this.travelCost,
    required this.toll,
    required this.routeIds,
    required this.regionIds,
    required this.danger,
  });

  final int distance;
  final int travelCost;
  final int toll;
  final List<String> routeIds;
  final List<String> regionIds;
  final int danger;
}

class WorldMapState {
  const WorldMapState({
    this.width = 100,
    this.height = 100,
    this.nodes = const [],
    this.routes = const [],
  });

  final int width;
  final int height;
  final List<WorldMapNode> nodes;
  final List<WorldMapRoute> routes;

  WorldMapNode? nodeForRegion(String regionId) {
    for (final node in nodes) {
      if (node.regionId == regionId) return node;
    }
    return null;
  }

  WorldRouteQuote? shortestRoute(String fromRegionId, String toRegionId) {
    if (fromRegionId == toRegionId) {
      return const WorldRouteQuote(
        distance: 0, travelCost: 0, toll: 0, routeIds: [], regionIds: [fromRegionId], danger: 0,
      );
    }
    if (nodeForRegion(fromRegionId) == null || nodeForRegion(toRegionId) == null) {
      return null;
    }

    final distances = <String, int>{fromRegionId: 0};
    final costs = <String, int>{fromRegionId: 0};
    final tolls = <String, int>{fromRegionId: 0};
    final dangers = <String, int>{fromRegionId: 0};
    final previousRegion = <String, String>{};
    final previousRoute = <String, WorldMapRoute>{};
    final remaining = nodes.map((node) => node.regionId).toSet();

    while (remaining.isNotEmpty) {
      String? current;
      for (final candidate in remaining) {
        if (distances.containsKey(candidate) &&
            (current == null || costs[candidate]! < costs[current]! ||
              (costs[candidate] == costs[current] && distances[candidate]! < distances[current]!))) {
          current = candidate;
        }
      }
      if (current == null) break;
      remaining.remove(current);
      if (current == toRegionId) break;

      for (final route in routes.where((item) =>
          item.enabled &&
          (item.fromRegionId == current || item.toRegionId == current))) {
        final next = route.fromRegionId == current
            ? route.toRegionId
            : route.fromRegionId;
        if (!remaining.contains(next)) continue;
        final nextDistance = distances[current]! + route.distance;
        final nextCost = costs[current]! + route.travelCost;
        if (!costs.containsKey(next) || nextCost < costs[next]! ||
            (nextCost == costs[next] && nextDistance < distances[next]!)) {
          distances[next] = nextDistance;
          costs[next] = nextCost;
          tolls[next] = tolls[current]! + route.toll;
          dangers[next] = dangers[current]! + route.danger;
          previousRegion[next] = current;
          previousRoute[next] = route;
        }
      }
    }

    if (!distances.containsKey(toRegionId)) return null;
    final routeIds = <String>[];
    final regionIds = <String>[toRegionId];
    var cursor = toRegionId;
    while (cursor != fromRegionId) {
      final route = previousRoute[cursor];
      final previous = previousRegion[cursor];
      if (route == null || previous == null) return null;
      routeIds.add(route.id);
      regionIds.add(previous);
      cursor = previous;
    }
    return WorldRouteQuote(
      distance: distances[toRegionId]!,
      travelCost: costs[toRegionId]!,
      toll: tolls[toRegionId]!,
      routeIds: routeIds.reversed.toList(),
      regionIds: regionIds.reversed.toList(),
      danger: dangers[toRegionId]!,
    );
  }

  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'nodes': nodes.map((node) => node.toJson()).toList(),
    'routes': routes.map((route) => route.toJson()).toList(),
  };

  factory WorldMapState.fromJson(Map<String, dynamic> json) => WorldMapState(
    width: json['width'] as int? ?? 100,
    height: json['height'] as int? ?? 100,
    nodes: (json['nodes'] as List? ?? const [])
        .map((item) => WorldMapNode.fromJson(item as Map<String, dynamic>))
        .toList(),
    routes: (json['routes'] as List? ?? const [])
        .map((item) => WorldMapRoute.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}
