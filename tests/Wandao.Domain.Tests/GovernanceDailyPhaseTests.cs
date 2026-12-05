using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class GovernanceDailyPhaseTests
{
    [Fact]
    public void Governance_applies_famine_inflation_and_severe_weather_pressure_to_order()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(90, [], [
                new Household("home", "river", Population: 10, Grain: 0)
            ], [
                new Region("river", "河谷", Price: 30, BasePrice: 10, Order: 60)
            ], [], [], WeatherSeed: 13));
        var phase = new GovernanceDailyPhase();

        var next = phase.Execute(initial, new WorldTickContext("governance-91", new WorldDay(91), 0));

        Assert.Equal(56, next.Society.Regions.Single().Order);
        Assert.Equal(60, initial.Society.Regions.Single().Order);
        Assert.Equal(0, next.Society.Households.Single().Grain);
    }

    [Fact]
    public void Governance_order_is_bounded_and_only_changes_the_region_order_field()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [], [], [
                new Region("river", "河谷", Warehouse: 80, Capacity: 200,
                    Price: 999, BasePrice: 10, Order: 0)
            ], [], [], WeatherSeed: 1));
        var next = new GovernanceDailyPhase().Execute(initial,
            new WorldTickContext("governance-11", new WorldDay(11), 0));

        Assert.Equal(0, next.Society.Regions.Single().Order);
        Assert.Equal(80, next.Society.Regions.Single().Warehouse);
        Assert.Equal(999, next.Society.Regions.Single().Price);
        Assert.Equal(0, initial.Society.Regions.Single().Order);
    }
}
