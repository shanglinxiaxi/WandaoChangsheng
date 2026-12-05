namespace Wandao.Domain;

/// <summary>
/// Deterministic daily population and household-cohort settlement.
/// Reads only the supplied candidate snapshot and returns a new candidate.
/// </summary>
public sealed class PopulationDailyPhase : IWorldTickPhase<IntegratedWorldState>
{
    public string PhaseId => "population";
    public int Order => 1;
    public IReadOnlyList<string> DependsOn => ["environment"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context)
    {
        var households = new List<Household>(candidate.Society.Households.Count);
        foreach (var home in candidate.Society.Households.OrderBy(x => x.Id, StringComparer.Ordinal))
        {
            var eaten = Math.Min(home.Grain, home.Population);
            var shortage = home.Population - eaten;
            var population = home.Population;
            var children = Math.Clamp(home.ChildCount, 0, population);
            var elders = Math.Clamp(home.ElderCount, 0, population - children);
            var adults = population - children - elders;
            var yearEnd = context.Day.Value % 360 == 0;

            if (yearEnd)
            {
                var matured = children > 0 ? (children + 19) / 20 : 0;
                var becameElder = adults > 0 ? (adults + 49) / 50 : 0;
                children -= matured;
                adults += matured - becameElder;
                elders += becameElder;
            }

            if (shortage > 0)
            {
                var deaths = Math.Clamp((shortage + 2) / 3, 0, population);
                population -= deaths;
                var removed = DistributeDeaths(deaths, children, adults, elders);
                children = removed.Children;
                adults = removed.Adults;
                elders = removed.Elders;
            }
            else if (home.Grain - eaten >= home.Population * 3 && context.Day.Value % 90 == 0)
            {
                var births = home.Population / 20;
                population = checked(population + births);
                children = checked(children + births);
            }

            if (children + adults + elders != population)
                throw new InvalidOperationException("家庭年龄结构与人口总数不一致：" + home.Id);

            households.Add(home with
            {
                Grain = home.Grain - eaten,
                Population = population,
                AgeYears = checked(home.AgeYears + (yearEnd ? 1 : 0)),
                ChildCount = children,
                AdultCount = adults,
                ElderCount = elders
            });
        }

        var regions = candidate.Society.Regions.Select(region =>
        {
            var shortage = candidate.Society.Households
                .Where(home => home.RegionId == region.Id)
                .Sum(home => Math.Max(0, home.Population - Math.Min(home.Grain, home.Population)));
            return shortage == 0 ? region : region with
            {
                Order = Math.Clamp(region.Order - (shortage + 9) / 10, 0, 100)
            };
        }).ToArray();

        return candidate with
        {
            Society = candidate.Society with
            {
                Households = households.AsReadOnly(),
                Regions = regions
            }
        };
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:population", context.Day,
            "population_settled", "population", "家庭口粮、年龄结构、出生与饥荒死亡结算完成")
    ];

    private static (int Children, int Adults, int Elders) DistributeDeaths(
        int deaths, int children, int adults, int elders)
    {
        var remaining = deaths;
        var removedChildren = Math.Min(children, remaining);
        remaining -= removedChildren;
        var removedAdults = Math.Min(adults, remaining);
        remaining -= removedAdults;
        var removedElders = Math.Min(elders, remaining);
        remaining -= removedElders;
        if (remaining != 0) throw new InvalidOperationException("年龄组死亡分配不守恒");
        return (children - removedChildren, adults - removedAdults, elders - removedElders);
    }
}

/// <summary>
/// Seasonal agricultural production from registered household farmland.
/// The deterministic weather function matches the legacy valley simulation.
/// </summary>
public sealed class AgricultureDailyPhase : IWorldTickPhase<IntegratedWorldState>
{
    public string PhaseId => "agriculture";
    public int Order => 2;
    public IReadOnlyList<string> DependsOn => ["population"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context)
    {
        var day = context.Day.Value;
        if (day % 90 != 0) return candidate;

        var weatherRoll = (candidate.Society.WeatherSeed + day * 17) % 20;
        var weatherFactor = weatherRoll < 2 ? 1 : weatherRoll < 5 ? 2 : weatherRoll < 10 ? 4 : 5;
        var seasonFactor = ((day - 1) / 90) % 4 == 3 ? 1 : 2;
        var households = candidate.Society.Households.Select(home =>
        {
            if (!home.HasLandRight || home.CultivatedArea <= 0 || home.LastHarvestDay > 0 && day - home.LastHarvestDay < 90)
                return home;
            var farmers = candidate.Society.People.Where(person =>
                person.Active && person.RegionId == home.RegionId &&
                person.HouseholdId == home.Id && person.Role == SocietyRole.Farmer).ToArray();
            if (farmers.Length == 0) return home;
            var skill = farmers.Sum(person => person.Skill + person.SkillRank(SocietySkill.Agriculture));
            var yield = checked(home.CultivatedArea * (weatherFactor + skill) * seasonFactor *
                home.LandQuality / 50);
            return home with
            {
                Grain = checked(home.Grain + yield),
                LastHarvestDay = day
            };
        }).ToArray();

        return candidate with { Society = candidate.Society with { Households = households } };
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:agriculture", context.Day,
            "agriculture_settled", "agriculture", "季节性耕作与粮食产出结算完成")
    ];
}

/// <summary>
/// Regional grain spoilage and supply/demand price convergence.
/// Cash, credit, rent, payroll and fiscal ledgers remain a separate migration slice.
/// </summary>
public sealed class EconomyDailyPhase : IWorldTickPhase<IntegratedWorldState>
{
    public string PhaseId => "economy";
    public int Order => 3;
    public IReadOnlyList<string> DependsOn => ["agriculture"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context)
    {
        var day = context.Day.Value;
        var weatherRoll = (candidate.Society.WeatherSeed + day * 17) % 20;
        var rainy = weatherRoll >= 5 && weatherRoll < 10;
        var droughtOrStorm = weatherRoll < 5;
        var summer = ((day - 1) / 90) % 4 == 1;
        var baseLossRate = summer || rainy ? 3 : 1;
        var households = candidate.Society.Households;
        var regions = candidate.Society.Regions.Select(region =>
        {
            var lossRate = Math.Clamp(baseLossRate - region.StorageProtection, 0, baseLossRate);
            var loss = region.Warehouse * lossRate / 100;
            var supply = checked(region.Warehouse - loss + region.Market);
            var demand = checked(region.DemandBonus + region.ConstructionDemand +
                households.Where(home => home.RegionId == region.Id).Sum(home => home.Population));
            var target = Math.Clamp(region.BasePrice * (demand + 1) / (supply + 1),
                1, checked(region.BasePrice * 4));
            var priceStress = region.Price > region.BasePrice * 2 ? 2 :
                region.Price > region.BasePrice ? 1 : 0;
            var weatherStress = droughtOrStorm ? 1 : 0;
            return region with
            {
                Warehouse = region.Warehouse - loss,
                Price = (region.Price * 3 + target) / 4,
                Order = Math.Clamp(region.Order - priceStress - weatherStress, 0, 100)
            };
        }).ToArray();

        return candidate with { Society = candidate.Society with { Regions = regions } };
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:economy", context.Day,
            "regional_economy_settled", "economy", "区域粮食损耗、供需与价格收敛结算完成")
    ];
}
