namespace Wandao.Domain;

public enum WorldTerrain { Plains, Forest, Hills, Mountain, River, Marsh, Coast, Desert }

public sealed record WorldMapNode(
    string Id, string RegionId, string Name, int X, int Y,
    WorldTerrain Terrain = WorldTerrain.Plains, int Elevation = 0,
    int StrategicValue = 0, IReadOnlyList<string>? ResourceTags = null);

public sealed record WorldMapRoute(
    string Id, string FromRegionId, string ToRegionId, int Distance,
    WorldTerrain Terrain = WorldTerrain.Plains, int RoadLevel = 0,
    int Danger = 0, int Toll = 0, bool Enabled = true)
{
    public int TerrainPenalty => Terrain switch
    {
        WorldTerrain.Plains => 0,
        WorldTerrain.Coast or WorldTerrain.Forest => 1,
        WorldTerrain.River or WorldTerrain.Desert => 2,
        WorldTerrain.Hills or WorldTerrain.Mountain or WorldTerrain.Marsh => 3,
        _ => throw new ArgumentOutOfRangeException(nameof(Terrain))
    };

    public int TravelCost => Math.Clamp((Distance * (4 - RoadLevel) + 3) / 4 + TerrainPenalty, 1, 999);
}

public sealed record WorldRouteQuote(
    int Distance, int TravelCost, int Toll, IReadOnlyList<string> RouteIds,
    IReadOnlyList<string> RegionIds, int Danger);

/// <summary>Deterministic, undirected Dijkstra routing ported from the Dart world map model.</summary>
public sealed record WorldMapState(
    int Width = 100, int Height = 100,
    IReadOnlyList<WorldMapNode>? Nodes = null,
    IReadOnlyList<WorldMapRoute>? Routes = null)
{
    public IReadOnlyList<WorldMapNode> NodeItems => Nodes ?? [];
    public IReadOnlyList<WorldMapRoute> RouteItems => Routes ?? [];

    public WorldRouteQuote? ShortestRoute(string fromRegionId, string toRegionId)
    {
        if (fromRegionId == toRegionId)
            return new WorldRouteQuote(0, 0, 0, [], [fromRegionId], 0);
        if (!NodeItems.Any(x => x.RegionId == fromRegionId) ||
            !NodeItems.Any(x => x.RegionId == toRegionId)) return null;

        var remaining = NodeItems.Select(x => x.RegionId).ToHashSet(StringComparer.Ordinal);
        var distance = new Dictionary<string, int>(StringComparer.Ordinal) { [fromRegionId] = 0 };
        var cost = new Dictionary<string, int>(StringComparer.Ordinal) { [fromRegionId] = 0 };
        var toll = new Dictionary<string, int>(StringComparer.Ordinal) { [fromRegionId] = 0 };
        var danger = new Dictionary<string, int>(StringComparer.Ordinal) { [fromRegionId] = 0 };
        var previousRegion = new Dictionary<string, string>(StringComparer.Ordinal);
        var previousRoute = new Dictionary<string, WorldMapRoute>(StringComparer.Ordinal);

        while (remaining.Count > 0)
        {
            var current = remaining.Where(distance.ContainsKey)
                .OrderBy(x => cost[x]).ThenBy(x => distance[x]).ThenBy(x => x, StringComparer.Ordinal)
                .FirstOrDefault();
            if (current is null) break;
            remaining.Remove(current);
            if (current == toRegionId) break;

            foreach (var route in RouteItems.Where(x => x.Enabled &&
                (x.FromRegionId == current || x.ToRegionId == current)).OrderBy(x => x.Id, StringComparer.Ordinal))
            {
                var next = route.FromRegionId == current ? route.ToRegionId : route.FromRegionId;
                if (!remaining.Contains(next)) continue;
                var nextDistance = distance[current] + route.Distance;
                var nextCost = cost[current] + route.TravelCost;
                if (!cost.ContainsKey(next) || nextCost < cost[next] ||
                    (nextCost == cost[next] && nextDistance < distance[next]))
                {
                    distance[next] = nextDistance;
                    cost[next] = nextCost;
                    toll[next] = toll[current] + route.Toll;
                    danger[next] = danger[current] + route.Danger;
                    previousRegion[next] = current;
                    previousRoute[next] = route;
                }
            }
        }

        if (!distance.ContainsKey(toRegionId)) return null;
        var routeIds = new List<string>();
        var regionIds = new List<string> { toRegionId };
        var cursor = toRegionId;
        while (cursor != fromRegionId)
        {
            if (!previousRoute.TryGetValue(cursor, out var route) ||
                !previousRegion.TryGetValue(cursor, out var previous)) return null;
            routeIds.Add(route.Id);
            regionIds.Add(previous);
            cursor = previous;
        }
        routeIds.Reverse();
        regionIds.Reverse();
        return new WorldRouteQuote(distance[toRegionId], cost[toRegionId], toll[toRegionId],
            routeIds.AsReadOnly(), regionIds.AsReadOnly(), danger[toRegionId]);
    }

    public void Validate(IReadOnlyList<Region> regions)
    {
        if (Width <= 0 || Height <= 0) throw new InvalidOperationException("地图宽高必须为正数");
        var regionIds = regions.Select(x => x.Id).ToHashSet(StringComparer.Ordinal);
        var nodeIds = new HashSet<string>(StringComparer.Ordinal);
        var nodeRegions = new HashSet<string>(StringComparer.Ordinal);
        foreach (var node in NodeItems)
            if (string.IsNullOrWhiteSpace(node.Id) || !nodeIds.Add(node.Id) ||
                !regionIds.Contains(node.RegionId) || !nodeRegions.Add(node.RegionId) ||
                node.X < 0 || node.X > Width || node.Y < 0 || node.Y > Height)
                throw new InvalidOperationException($"地图节点数据无效：{node.Id}");
        var routeIds = new HashSet<string>(StringComparer.Ordinal);
        foreach (var route in RouteItems)
            if (string.IsNullOrWhiteSpace(route.Id) || !routeIds.Add(route.Id) ||
                route.FromRegionId == route.ToRegionId ||
                !nodeRegions.Contains(route.FromRegionId) || !nodeRegions.Contains(route.ToRegionId) ||
                route.Distance <= 0 || route.RoadLevel is < 0 or > 3 ||
                route.Danger < 0 || route.Toll < 0)
                throw new InvalidOperationException($"地图路线数据无效：{route.Id}");
    }
}
