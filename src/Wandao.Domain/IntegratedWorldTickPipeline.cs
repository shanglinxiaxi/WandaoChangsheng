namespace Wandao.Domain;

/// <summary>
/// Canonical production tick pipeline. Domain stages propose snapshot deltas; society, tasks and travel
/// execute sequentially on the merged private candidate. All ten stages share one atomic commit.
/// </summary>
public static class IntegratedWorldTickPipeline
{
    public static IReadOnlyList<IWorldTickPhase<IntegratedWorldState>> CreateDefault() =>
        Array.AsReadOnly<IWorldTickPhase<IntegratedWorldState>>(
        [
            new EnvironmentDailyPhase(),
            new PopulationDailyPhase(),
            new AgricultureDailyPhase(),
            new EconomyDailyPhase(),
            new ConstructionDailyPhase(),
            new GovernanceDailyPhase(),
            new CultivationDailyPhase(),
            new SocietyDynamicsDailyPhase(),
            new TaskDailyPhase(),
            new WorldTravelDailyPhase()
        ]);
}
