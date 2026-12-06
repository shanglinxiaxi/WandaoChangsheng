namespace Wandao.Domain;

public enum WorldTravelStatus { Traveling, Interrupted, Arrived, Cancelled }

/// <summary>
/// Durable person-level journey state. CurrentLegIndex identifies the last reached region;
/// RemainingLegDays is the countdown to the next reached region. The record is part of the
/// canonical world snapshot, so an interrupted journey survives checkpoint restoration.
/// </summary>
public sealed record WorldTravelRecord(
    string Id,
    IReadOnlyList<string> ActorIds,
    string OriginRegionId,
    string DestinationRegionId,
    IReadOnlyList<string> RegionPath,
    IReadOnlyList<string> RouteIds,
    IReadOnlyList<int> LegTravelDays,
    int CurrentLegIndex,
    int RemainingLegDays,
    int DepartedDay,
    WorldTravelStatus Status = WorldTravelStatus.Traveling,
    string? InterruptionReason = null);

public static class WorldTravelEngine
{
    public static IntegratedWorldState Start(
        IntegratedWorldState state, string travelId, IReadOnlyList<string> actorIds,
        string originRegionId, string destinationRegionId, WorldDay day)
    {
        if (state == null) throw new ArgumentNullException(nameof(state));
        if (string.IsNullOrWhiteSpace(travelId)) throw new ArgumentException("旅行编号不能为空", nameof(travelId));
        if (actorIds == null || actorIds.Count == 0 ||
            actorIds.Any(string.IsNullOrWhiteSpace) ||
            actorIds.Distinct(StringComparer.Ordinal).Count() != actorIds.Count)
            throw new InvalidOperationException("旅行人员不能为空且不能重复");
        if (day.Value != state.Society.Day)
            throw new InvalidOperationException("旅行出发日必须与当前世界日一致");
        if (state.WorldTravelItems.Any(item => item.Id == travelId))
            throw new InvalidOperationException("旅行编号已存在");
        if (state.WorldTravelItems.Any(item =>
            item.Status is WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted &&
            item.ActorIds.Intersect(actorIds, StringComparer.Ordinal).Any()))
            throw new InvalidOperationException("旅行人员已经处于另一段未结束的旅途中");

        var map = state.Map ?? throw new InvalidOperationException("世界地图尚未配置，不能出发");
        var quote = map.ShortestRoute(originRegionId, destinationRegionId)
            ?? throw new InvalidOperationException("出发地与目的地之间没有可通行路线");
        if (quote.RegionIds.Count < 2 || quote.RouteIds.Count != quote.RegionIds.Count - 1)
            throw new InvalidOperationException("路线数据不完整");

        foreach (var actorId in actorIds)
        {
            var person = state.Society.People.FirstOrDefault(item => item.Id == actorId);
            if (person == null || !person.Active || person.RegionId != originRegionId || person.Energy <= 0)
                throw new InvalidOperationException("旅行人员不存在、未在岗、精力不足或不在出发地：" + actorId);
        }

        var routeById = map.RouteItems.ToDictionary(item => item.Id, StringComparer.Ordinal);
        var legDays = quote.RouteIds.Select(routeId =>
        {
            if (!routeById.TryGetValue(routeId, out var route))
                throw new InvalidOperationException("路线引用不存在：" + routeId);
            return Math.Max(1, (route.TravelCost + 1) / 2);
        }).ToArray();

        var travel = new WorldTravelRecord(
            travelId, actorIds.ToArray(), originRegionId, destinationRegionId,
            quote.RegionIds.ToArray(), quote.RouteIds.ToArray(), legDays,
            0, legDays[0], day.Value);
        return state with { WorldTravels = state.WorldTravelItems.Append(travel).ToArray() };
    }

    public static IntegratedWorldState Interrupt(
        IntegratedWorldState state, string travelId, string reason)
    {
        if (string.IsNullOrWhiteSpace(reason)) throw new ArgumentException("中断原因不能为空", nameof(reason));
        var index = state.WorldTravelItems.ToList().FindIndex(item => item.Id == travelId);
        if (index < 0) throw new InvalidOperationException("旅行记录不存在：" + travelId);
        var travel = state.WorldTravelItems[index];
        if (travel.Status != WorldTravelStatus.Traveling)
            throw new InvalidOperationException("只有进行中的旅行可以中断");
        return Replace(state, index, travel with
        {
            Status = WorldTravelStatus.Interrupted,
            InterruptionReason = reason
        });
    }

    public static IntegratedWorldState Resume(IntegratedWorldState state, string travelId)
    {
        var index = state.WorldTravelItems.ToList().FindIndex(item => item.Id == travelId);
        if (index < 0) throw new InvalidOperationException("旅行记录不存在：" + travelId);
        var travel = state.WorldTravelItems[index];
        if (travel.Status != WorldTravelStatus.Interrupted)
            throw new InvalidOperationException("只有已中断的旅行可以恢复");
        return Replace(state, index, travel with
        {
            Status = WorldTravelStatus.Traveling,
            InterruptionReason = null
        });
    }

    public static IntegratedWorldState Cancel(IntegratedWorldState state, string travelId)
    {
        var index = state.WorldTravelItems.ToList().FindIndex(item => item.Id == travelId);
        if (index < 0) throw new InvalidOperationException("旅行记录不存在：" + travelId);
        var travel = state.WorldTravelItems[index];
        if (travel.Status is not (WorldTravelStatus.Traveling or WorldTravelStatus.Interrupted))
            throw new InvalidOperationException("只有未结束的旅行可以取消");
        return Replace(state, index, travel with
        {
            Status = WorldTravelStatus.Cancelled,
            RemainingLegDays = 0,
            InterruptionReason = null
        });
    }

    private static IntegratedWorldState Replace(IntegratedWorldState state, int index, WorldTravelRecord value)
    {
        var items = state.WorldTravelItems.ToArray();
        items[index] = value;
        return state with { WorldTravels = items };
    }
}

/// <summary>Moves travelers between reached route nodes as part of the atomic daily world tick.</summary>
public sealed class WorldTravelDailyPhase : IWorldSequentialTickPhase<IntegratedWorldState>
{
    public string PhaseId => "travel";
    public int Order => 9;
    public IReadOnlyList<string> DependsOn => ["tasks"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        ExecuteWithEvents(candidate, context).State;

    public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
        IntegratedWorldState candidate, WorldTickContext context)
    {
        var people = candidate.Society.People.ToArray();
        var travels = candidate.WorldTravelItems.ToArray();
        var events = new List<WorldEvent>();

        for (var index = 0; index < travels.Length; index++)
        {
            var travel = travels[index];
            if (travel.Status != WorldTravelStatus.Traveling) continue;

            var actors = travel.ActorIds.Select(id => Array.FindIndex(people, person => person.Id == id)).ToArray();
            if (actors.Any(actorIndex => actorIndex < 0 || !people[actorIndex].Active))
            {
                travels[index] = travel with
                {
                    Status = WorldTravelStatus.Interrupted,
                    InterruptionReason = "旅行人员离岗或不存在"
                };
                continue;
            }

            if (travel.RemainingLegDays > 1)
            {
                travels[index] = travel with { RemainingLegDays = travel.RemainingLegDays - 1 };
                foreach (var actorIndex in actors)
                    people[actorIndex] = people[actorIndex] with
                    {
                        Energy = Math.Max(0, people[actorIndex].Energy - 1)
                    };
                continue;
            }

            var nextRegionIndex = travel.CurrentLegIndex + 1;
            if (nextRegionIndex >= travel.RegionPath.Count)
                throw new InvalidOperationException("旅行路线索引越界：" + travel.Id);
            var reachedRegion = travel.RegionPath[nextRegionIndex];
            foreach (var actorIndex in actors)
                people[actorIndex] = people[actorIndex] with
                {
                    RegionId = reachedRegion,
                    Energy = Math.Max(0, people[actorIndex].Energy - 1)
                };

            if (nextRegionIndex == travel.RegionPath.Count - 1)
            {
                travels[index] = travel with
                {
                    CurrentLegIndex = nextRegionIndex,
                    RemainingLegDays = 0,
                    Status = WorldTravelStatus.Arrived,
                    InterruptionReason = null
                };
                events.Add(new WorldEvent(
                    "travel:" + travel.Id + ":arrived", context.Day,
                    "world_travel_arrived", travel.Id,
                    "旅行抵达目的地：" + travel.DestinationRegionId));
            }
            else
            {
                travels[index] = travel with
                {
                    CurrentLegIndex = nextRegionIndex,
                    RemainingLegDays = travel.LegTravelDays[nextRegionIndex],
                    InterruptionReason = null
                };
                events.Add(new WorldEvent(
                    "travel:" + travel.Id + ":region:" + reachedRegion + ":" + context.Day.Value,
                    context.Day, "world_travel_region_reached", travel.Id,
                    "旅行抵达中途地区：" + reachedRegion));
            }
        }

        var next = candidate with
        {
            Society = candidate.Society with { People = people },
            WorldTravels = travels
        };
        var records = next.EventItems.Concat(events.Select(item => new WorldEventRecord(
            item.EventId, item.Day.Value, item.EventType, item.Payload, item.AggregateId))).ToArray();
        next = next with { Events = records };
        return (next, events.AsReadOnly());
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) => Array.Empty<WorldEvent>();
}
