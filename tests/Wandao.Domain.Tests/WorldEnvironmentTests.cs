using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldEnvironmentTests
{
    [Theory]
    [InlineData(1, WorldSeason.Spring)]
    [InlineData(90, WorldSeason.Spring)]
    [InlineData(91, WorldSeason.Summer)]
    [InlineData(180, WorldSeason.Summer)]
    [InlineData(181, WorldSeason.Autumn)]
    [InlineData(270, WorldSeason.Autumn)]
    [InlineData(271, WorldSeason.Winter)]
    [InlineData(360, WorldSeason.Winter)]
    [InlineData(361, WorldSeason.Spring)]
    public void Season_uses_ninety_day_quarters(int day, WorldSeason expected)
    {
        Assert.Equal(expected, WorldEnvironmentRules.ForDay(17, day).Season);
    }

    [Theory]
    [InlineData(0, WorldWeather.Drought)]
    [InlineData(3, WorldWeather.Storm)]
    [InlineData(5, WorldWeather.Rain)]
    [InlineData(10, WorldWeather.Clear)]
    public void Weather_uses_deterministic_twenty_step_seed_roll(int roll, WorldWeather expected)
    {
        var day = 1;
        var seed = roll - day * 17;
        Assert.Equal(expected, WorldEnvironmentRules.ForDay(seed, day).Weather);
    }

    [Fact]
    public void Environment_phase_proposes_only_environment_state()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(90, [], [], [new Region("r", "河谷")], [], [], WeatherSeed: 17));
        var phase = new EnvironmentDailyPhase();
        var proposal = phase.Propose(initial, new WorldTickContext("env-91", new WorldDay(91), 0));
        var applied = proposal.Apply(initial);

        Assert.Null(initial.Environment);
        Assert.Equal(91, applied.Environment!.Day);
        Assert.Equal(WorldSeason.Summer, applied.Environment.Season);
        Assert.Equal(initial.Society, applied.Society);
        Assert.Equal(initial.Society.Regions, applied.Society.Regions);
    }
}
