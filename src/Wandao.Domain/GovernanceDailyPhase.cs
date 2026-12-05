namespace Wandao.Domain;

/// <summary>
/// Applies public-order pressure from food shortage, market inflation and severe weather.
/// It proposes only regional order changes and reads the shared baseline snapshot.
/// </summary>
public sealed class GovernanceDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "governance";
    public int Order => 5;
    public IReadOnlyList<string> DependsOn => ["construction"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var environment = WorldEnvironmentRules.ForDay(
            snapshot.Society.WeatherSeed, context.Day.Value);
        var weatherStress = environment.Weather is WorldWeather.Drought or WorldWeather.Storm ? 1 : 0;
        var orderDeltas = snapshot.Society.Regions.ToDictionary(region => region.Id, region =>
        {
            var shortage = snapshot.Society.Households
                .Where(home => home.RegionId == region.Id)
                .Sum(home => Math.Max(0, home.Population - Math.Min(home.Grain, home.Population)));
            var famineStress = (shortage + 9) / 10;
            var priceStress = region.Price > region.BasePrice * 2 ? 2 :
                region.Price > region.BasePrice ? 1 : 0;
            return famineStress + priceStress + weatherStress;
        }, StringComparer.Ordinal);

        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            Society = current.Society with
            {
                Regions = current.Society.Regions.Select(region => region with
                {
                    Order = Math.Clamp(region.Order - orderDeltas[region.Id], 0, 100)
                }).ToArray()
            }
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:governance", context.Day,
            "regional_governance_settled", "governance",
            "地区秩序根据粮食短缺、市场压力与恶劣天气完成结算")
    ];
}
