namespace Wandao.Domain;

/// <summary>
/// Canonical production tick pipeline. All eight required stages use snapshot-only
/// proposals and execute through one IntegratedWorldKernel commit.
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
            new TaskDailyPhase()
        ]);
}
