namespace Wandao.Domain;

public enum CultivationRealm
{
    Mortal, QiRefining, Foundation, GoldenCore, NascentSoul,
    SpiritTransformation, VoidRefinement, Integration, Mahayana, Immortal
}

public sealed record CultivationTechnique(
    string Id,
    string Name,
    int Tier = 1,
    int Proficiency = 0,
    int BonusPercent = 0,
    int Compatibility = 100,
    IReadOnlyList<string>? Defects = null,
    string Source = "传承",
    string Direction = "炼气",
    string Principle = "循序吐纳")
{
    public int EffectiveBonusPercent =>
        Math.Clamp(BonusPercent + Tier * 3 + Proficiency / 250, 0, 80);
}

public sealed record CultivationProfile(
    string PersonId,
    int Constitution = 0,
    int Comprehension = 0,
    int Experience = 0,
    int Energy = 100,
    int SpiritStones = 0,
    CultivationRealm Realm = CultivationRealm.Mortal,
    int RealmProgress = 0,
    int RealmStage = 0,
    int DailyExperience = 0,
    int LastPracticeDay = -1,
    int InsightCount = 0,
    CultivationTechnique? Technique = null,
    IReadOnlyList<CultivationTechnique>? Techniques = null,
    bool AutoCultivation = false);

/// <summary>
/// Deterministic background cultivation. Only cultivation profiles are changed; the
/// profile is calculated from the immutable baseline and merged as a local proposal.
/// </summary>
public sealed class CultivationDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "cultivation";
    public int Order => 6;
    public IReadOnlyList<string> DependsOn => ["governance"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var day = context.Day.Value;
        var updates = new Dictionary<string, CultivationProfile>(StringComparer.Ordinal);
        foreach (var profile in snapshot.CultivationProfileItems.OrderBy(item => item.PersonId, StringComparer.Ordinal))
        {
            if (!profile.AutoCultivation || profile.LastPracticeDay >= day)
                continue;
            var person = snapshot.Society.People.FirstOrDefault(item =>
                item.Id == profile.PersonId && item.Active);
            if (person is null) continue;

            var elapsed = Math.Clamp(day - profile.LastPracticeDay, 1, 365);
            var energy = Math.Clamp(profile.Energy + elapsed * 25, 0, 100);
            var rested = profile with
            {
                Energy = energy,
                DailyExperience = 0,
                LastPracticeDay = day
            };
            if (energy < 20)
            {
                updates[profile.PersonId] = rested;
                continue;
            }

            const int hours = 4;
            const int energyCostPerHour = 5;
            const int realmDailyCap = 100;
            const int environmentQuality = 20;
            var energyCost = hours * energyCostPerHour;
            var dailyUsed = rested.DailyExperience;
            var remainingDaily = Math.Clamp(realmDailyCap - dailyUsed, 0, realmDailyCap);
            if (remainingDaily == 0)
            {
                updates[profile.PersonId] = rested;
                continue;
            }

            var technique = rested.Technique;
            var techniqueBonus = technique is null
                ? 0
                : technique.EffectiveBonusPercent * technique.Compatibility / 100;
            var rootBonus = Math.Clamp(rested.Constitution * 2, 0, 100);
            var environmentBonus = environmentQuality / 5;
            var rawGain = (long)25 * (100 + rootBonus) *
                (100 + techniqueBonus) * (100 + environmentBonus) / 1_000_000;
            var gain = (int)Math.Clamp(rawGain, 0L, (long)remainingDaily);

            var techniqueProficiency = technique?.Proficiency ?? 0;
            var insightChance = (int)Math.Clamp(
                (long)rested.Comprehension * 50 + techniqueProficiency / 10 +
                (long)environmentQuality * 15 + (long)person.Level * 25,
                0L, 3500L);
            var codeSum = rested.PersonId.Sum(character => (int)character);
            var insightRoll = (int)(((long)day * 97 + codeSum +
                (long)rested.InsightCount * 31 + (long)rested.DailyExperience * 17 +
                (long)techniqueProficiency * 13) % 10_000);
            var insight = insightRoll < insightChance;

            CultivationTechnique? improvedTechnique = technique;
            IReadOnlyList<CultivationTechnique> techniques = rested.Techniques ?? [];
            if (technique is not null)
            {
                var improved = technique with
                {
                    Proficiency = Math.Clamp(
                        technique.Proficiency + hours * (insight ? 35 : 12), 0, 10_000)
                };
                improvedTechnique = improved;
                techniques = techniques.Where(item => item.Id != improved.Id)
                    .Append(improved).ToArray();
            }

            updates[profile.PersonId] = rested with
            {
                Experience = checked(rested.Experience + gain),
                Energy = energy - energyCost,
                RealmProgress = checked(rested.RealmProgress + gain),
                DailyExperience = dailyUsed + gain,
                InsightCount = checked(rested.InsightCount + (insight ? 1 : 0)),
                Technique = improvedTechnique,
                Techniques = techniques
            };
        }

        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            CultivationProfiles = current.CultivationProfileItems.Select(profile =>
                updates.TryGetValue(profile.PersonId, out var updated) ? updated : profile).ToArray()
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:cultivation", context.Day,
            "cultivation_settled", "cultivation", "自动修行、精力恢复、修为增长与功法熟练度结算完成")
    ];
}
