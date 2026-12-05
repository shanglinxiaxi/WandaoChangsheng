using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldMapRoutingTests
{
    private static IntegratedWorldState State(WorldMapState map) => new(
        new SocietyState(1,
            [new Person("carrier", "运夫", SocietyRole.Carrier, "river")],
            [], [new Region("river", "河谷"), new Region("harbor", "东港"), new Region("north", "北林")],
            [], []),
        Buildings: [new Building("north-fort", "north", BuildingType.Castle)],
        Map: map);

    [Fact]
    public void Shortest_route_prefers_lower_travel_friction_and_accumulates_metadata()
    {
        var map = new WorldMapState(Nodes: [
            new("a", "river", "河谷", 20, 50),
            new("b", "harbor", "东港", 80, 50),
            new("c", "north", "北林", 50, 10)
        ], Routes: [
            new("direct", "river", "harbor", 8, Toll: 2, Danger: 20),
            new("rn", "river", "north", 3, RoadLevel: 2, Toll: 1, Danger: 5),
            new("nh", "north", "harbor", 3, RoadLevel: 2, Toll: 1, Danger: 5)
        ]);
        var quote = map.ShortestRoute("river", "harbor");
        Assert.NotNull(quote);
        Assert.Equal(new[] { "rn", "nh" }, quote.RouteIds);
        Assert.Equal(new[] { "river", "north", "harbor" }, quote.RegionIds);
        Assert.Equal(6, quote.Distance);
        Assert.Equal(4, quote.TravelCost);
        Assert.Equal(2, quote.Toll);
        Assert.Equal(10, quote.Danger);
    }

    [Fact]
    public void Cross_region_task_receives_route_quote_and_intermediate_fortification_protection()
    {
        var map = new WorldMapState(Nodes: [
            new("a", "river", "河谷", 10, 50),
            new("b", "north", "北林", 50, 10),
            new("c", "harbor", "东港", 90, 50)
        ], Routes: [
            new("rn", "river", "north", 2, RoadLevel: 1, Danger: 20),
            new("nh", "north", "harbor", 2, RoadLevel: 1, Danger: 20)
        ]);
        var result = new WorldTransactionEngine().Execute(State(map), "route-task", [
            new DomainWorldIntent("schedule", DomainWorldIntentType.ScheduleSocietyTask, "river",
                ActorIds: ["carrier"],
                SocietyTask: new SocietyTask("shipment", SocietyAction.Transport, ["carrier"],
                    "river", TargetRegionId: "harbor", Amount: 5))
        ], advanceDay: false);
        var task = Assert.Single(result.State.Society.Tasks);
        Assert.Equal(4, task.RouteCost);
        Assert.Equal(0, task.RouteToll);
        Assert.Equal(32, task.RouteDanger);
        Assert.Equal(2, task.TravelDays);
    }

    [Fact]
    public void Disabled_route_does_not_create_connectivity_and_transaction_rolls_back()
    {
        var map = new WorldMapState(Nodes: [
            new("a", "river", "河谷", 10, 10),
            new("b", "harbor", "东港", 90, 90)
        ], Routes: [new("closed", "river", "harbor", 5, Enabled: false)]);
        var initial = State(map);
        Assert.Throws<InvalidOperationException>(() => new WorldTransactionEngine().Execute(initial, "no-road", [
            new DomainWorldIntent("schedule", DomainWorldIntentType.ScheduleSocietyTask, "river",
                ActorIds: ["carrier"],
                SocietyTask: new SocietyTask("shipment", SocietyAction.Transport, ["carrier"],
                    "river", TargetRegionId: "harbor"))
        ], advanceDay: false));
        Assert.Empty(initial.Society.Tasks);
        Assert.Empty(initial.EventItems);
    }

    [Fact]
    public void Invalid_map_topology_is_rejected_before_transaction()
    {
        var invalid = State(new WorldMapState(Nodes: [
            new("a", "river", "河谷", 10, 10),
            new("b", "missing", "未知", 20, 20)
        ]));
        Assert.Throws<InvalidOperationException>(() => new WorldTransactionEngine().Execute(
            invalid, "invalid-map", [], advanceDay: false));
    }
}
