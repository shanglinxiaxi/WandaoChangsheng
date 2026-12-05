namespace Wandao.Domain;

public enum WorldSeason { Spring, Summer, Autumn, Winter }
public enum WorldWeather { Clear, Rain, Drought, Storm }

public sealed record WorldEnvironmentState(
    int Day,
    WorldSeason Season,
    WorldWeather Weather);

public static class WorldEnvironmentRules
{
    public static WorldEnvironmentState ForDay(int weatherSeed, int day)
    {
        if (day < 1) throw new ArgumentOutOfRangeException(nameof(day));
        var roll = ((long)weatherSeed + (long)day * 17) % 20;
        if (roll < 0) roll += 20;
        var weather = roll switch
        {
            < 2 => WorldWeather.Drought,
            < 5 => WorldWeather.Storm,
            < 10 => WorldWeather.Rain,
            _ => WorldWeather.Clear
        };
        var season = (((day - 1) / 90) % 4) switch
        {
            0 => WorldSeason.Spring,
            1 => WorldSeason.Summer,
            2 => WorldSeason.Autumn,
            _ => WorldSeason.Winter
        };
        return new WorldEnvironmentState(day, season, weather);
    }

    public static int AgriculturalWeatherFactor(WorldWeather weather) => weather switch
    {
        WorldWeather.Drought => 1,
        WorldWeather.Storm => 2,
        WorldWeather.Rain => 4,
        _ => 5
    };

    public static int AgriculturalSeasonFactor(WorldSeason season) =>
        season == WorldSeason.Winter ? 1 : 2;

    public static int StorageLossRate(WorldEnvironmentState environment) =>
        environment.Season == WorldSeason.Summer || environment.Weather == WorldWeather.Rain ? 3 : 1;
}

/// <summary>
/// Calculates a deterministic environment snapshot for the target world day.
/// It publishes only the environment aggregate as a local proposal.
/// </summary>
public sealed class EnvironmentDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "environment";
    public int Order => 0;
    public IReadOnlyList<string> DependsOn => [];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var environment = WorldEnvironmentRules.ForDay(snapshot.Society.WeatherSeed, context.Day.Value);
        return new WorldTickProposal<IntegratedWorldState>(current =>
            current with { Environment = environment });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:environment", context.Day,
            "environment_updated", "environment",
            "世界天气与季节更新为目标日期的确定性环境状态")
    ];
}
