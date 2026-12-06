namespace Wandao.Domain;

public static class HouseholdPopulationIdentityMigration
{
    public static (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) Materialize(
        IntegratedWorldState source, int day, string tickId)
    {
        if (source is null) throw new ArgumentNullException(nameof(source));
        if (day < 1) throw new ArgumentOutOfRangeException(nameof(day));
        if (string.IsNullOrWhiteSpace(tickId)) throw new ArgumentException("结算编号不能为空", nameof(tickId));

        var people = source.Society.People.ToList();
        var profiles = source.PersonProfileItems.ToDictionary(item => item.PersonId, StringComparer.Ordinal);
        var events = new List<WorldEvent>();

        foreach (var home in source.Society.Households.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            if (home.Population < 0)
                throw new InvalidOperationException("家庭人口不能为负数：" + home.Id);

            var active = people.Where(person => person.Active && person.HouseholdId == home.Id)
                .OrderBy(person => person.Id, StringComparer.Ordinal).ToArray();
            if (active.Length > home.Population)
                throw new InvalidOperationException(
                    $"家庭 {home.Id} 的有效人物档案数 {active.Length} 超过聚合人口 {home.Population}，拒绝破坏性迁移");

            var childTarget = Math.Clamp(home.ChildCount, 0, home.Population);
            var elderTarget = Math.Clamp(home.ElderCount, 0, home.Population - childTarget);
            var adultTarget = home.Population - childTarget - elderTarget;
            var knownChildren = 0;
            var knownAdults = 0;
            var knownElders = 0;
            foreach (var person in active)
            {
                var profile = profiles.GetValueOrDefault(person.Id);
                var age = profile is null
                    ? Math.Max(0, home.AgeYears)
                    : (int)Math.Clamp(((long)day - profile.BirthDay) / 360L, 0L, int.MaxValue);
                if (profile?.Stage == LifeStage.Child || (profile is null && age < 16)) knownChildren++;
                else if (profile?.Stage == LifeStage.Elder || (profile is null && age >= 65)) knownElders++;
                else knownAdults++;
            }

            var nextIndex = people.Where(person => person.HouseholdId == home.Id)
                .Select(person => ParseSequence(person.Id, home.Id))
                .DefaultIfEmpty(0).Max() + 1;
            var missing = home.Population - active.Length;
            for (var offset = 0; offset < missing; offset++)
            {
                var cohort = ChooseCohort(
                    childTarget - knownChildren, adultTarget - knownAdults, elderTarget - knownElders);
                var id = $"resident:{home.Id}:{nextIndex++:D6}";
                var ageYears = AgeForCohort(id, cohort);
                var birthDay = (int)Math.Clamp((long)day - (long)ageYears * 360L, int.MinValue, int.MaxValue);
                var person = new Person(
                    id, $"居民{nextIndex - 1}", home.Farmland > 0 ? SocietyRole.Farmer : SocietyRole.Merchant,
                    home.RegionId, home.Id, Skill: 1, Energy: 50, Active: true);
                people.Add(person);
                profiles.Add(id, new PersonLifeProfile(
                    id, PersonSex.Unknown, birthDay, Health: 100,
                    LastAgedDay: day,
                    Stage: cohort switch
                    {
                        Cohort.Child => LifeStage.Child,
                        Cohort.Elder => LifeStage.Elder,
                        _ => LifeStage.Adult
                    }));
                if (cohort == Cohort.Child) knownChildren++;
                else if (cohort == Cohort.Elder) knownElders++;
                else knownAdults++;
            }

            if (missing > 0)
                events.Add(new WorldEvent(
                    $"tick:{tickId}:population-materialized:{home.Id}", new WorldDay(day),
                    "household_population_materialized", home.Id,
                    $"家庭 {home.Id} 将 {missing} 名聚合居民迁移为独立人物档案"));
        }

        var state = source with
        {
            Society = source.Society with { People = people.ToArray() },
            PersonProfiles = profiles.Values.OrderBy(item => item.PersonId, StringComparer.Ordinal).ToArray()
        };
        var violations = state.ValidateInvariants();
        if (violations.Count > 0)
            throw new InvalidOperationException("人口个体化迁移违反世界不变量：" + string.Join("；", violations));
        return (state, events.AsReadOnly());
    }

    private enum Cohort { Child, Adult, Elder }

    private static Cohort ChooseCohort(int children, int adults, int elders)
    {
        if (children > 0 && children >= adults && children >= elders) return Cohort.Child;
        if (elders > 0 && elders > children && elders >= adults) return Cohort.Elder;
        if (adults > 0) return Cohort.Adult;
        if (children > 0) return Cohort.Child;
        if (elders > 0) return Cohort.Elder;
        return Cohort.Adult;
    }

    private static int AgeForCohort(string id, Cohort cohort)
    {
        var roll = StableHash(id) % 1000;
        return cohort switch
        {
            Cohort.Child => (int)(roll % 16),
            Cohort.Adult => 16 + (int)(roll % 49),
            _ => 65 + (int)(roll % 26)
        };
    }

    private static int ParseSequence(string id, string householdId)
    {
        var prefix = $"resident:{householdId}:";
        return id.StartsWith(prefix, StringComparison.Ordinal) &&
            int.TryParse(id.AsSpan(prefix.Length), out var value) ? value : 0;
    }

    private static uint StableHash(string value)
    {
        var hash = 2166136261u;
        foreach (var character in value)
        {
            hash ^= character;
            hash *= 16777619u;
        }
        return hash;
    }
}
