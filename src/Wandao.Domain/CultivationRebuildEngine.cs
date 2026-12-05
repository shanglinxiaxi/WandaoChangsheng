namespace Wandao.Domain;

public enum CultivationRebuildKind { Reincarnation, DisperseAndRebuild }

/// <summary>
/// Rebuilds cultivation without rewinding the world calendar or rewriting a person's social
/// history. Reincarnation is the major reset; dispersal is a narrower cultivation reset.
/// </summary>
public static class CultivationRebuildEngine
{
    public static (IntegratedWorldState State, WorldEvent Event) Reincarnate(
        IntegratedWorldState source, string personId, WorldDay day, string? inheritedTechniqueId = null)
    {
        var current = RequireCurrentProfile(source, personId, day);
        CultivationTechnique? inherited = null;
        if (!string.IsNullOrWhiteSpace(inheritedTechniqueId))
        {
            inherited = (current.Techniques ?? [])
                .FirstOrDefault(item => item.Id == inheritedTechniqueId);
            if (inherited is null && current.Technique?.Id == inheritedTechniqueId)
                inherited = current.Technique;
            if (inherited is null)
                throw new InvalidOperationException("所选传承功法不属于该人物");
            inherited = inherited with { Source = "转生传承" };
        }

        var rebuilt = new CultivationProfile(
            personId,
            Energy: current.Energy,
            SpiritStones: current.SpiritStones,
            LastPracticeDay: day.Value,
            Technique: inherited,
            Techniques: inherited is null ? [] : [inherited],
            AutoCultivation: current.AutoCultivation);
        var description = inherited is null
            ? $"人物 {personId} 完成转生，大修归零，未选择传承"
            : $"人物 {personId} 完成转生，选择传承功法 {inherited.Name}";
        return Commit(source, rebuilt, day, personId, CultivationRebuildKind.Reincarnation, description);
    }

    public static (IntegratedWorldState State, WorldEvent Event) DisperseAndRebuild(
        IntegratedWorldState source, string personId, WorldDay day)
    {
        var current = RequireCurrentProfile(source, personId, day);
        var rebuilt = current with
        {
            Realm = CultivationRealm.Mortal,
            RealmProgress = 0,
            RealmStage = 0,
            DailyExperience = 0,
            LastPracticeDay = day.Value
        };
        return Commit(source, rebuilt, day, personId, CultivationRebuildKind.DisperseAndRebuild,
            $"人物 {personId} 散功重修，保留根骨、悟性与功法传承");
    }

    private static CultivationProfile RequireCurrentProfile(
        IntegratedWorldState source, string personId, WorldDay day)
    {
        if (source is null) throw new ArgumentNullException(nameof(source));
        if (string.IsNullOrWhiteSpace(personId)) throw new ArgumentException("人物编号不能为空", nameof(personId));
        if (day.Value < source.Society.Day)
            throw new InvalidOperationException("世界纪年不可回溯");
        if (source.Society.People.All(person => person.Id != personId || !person.Active))
            throw new InvalidOperationException("只有当前存活人物可以重修");
        var profile = source.CultivationProfileItems.FirstOrDefault(item => item.PersonId == personId)
            ?? throw new InvalidOperationException("修行档案不存在：" + personId);
        if (day.Value < profile.LastPracticeDay)
            throw new InvalidOperationException("人物修行历史不可回溯");
        return profile;
    }

    private static (IntegratedWorldState State, WorldEvent Event) Commit(
        IntegratedWorldState source, CultivationProfile updated, WorldDay day,
        string personId, CultivationRebuildKind kind, string description)
    {
        var eventId = $"cultivation:rebuild:{personId}:{day.Value}";
        if (source.EventItems.Any(item => item.Id == eventId))
            throw new InvalidOperationException("同一人物同一世界日不能重复重修");
        var eventType = kind == CultivationRebuildKind.Reincarnation
            ? "cultivation_reincarnated" : "cultivation_dispersed";
        var worldEvent = new WorldEvent(eventId, day, eventType, personId, description);
        var state = source with
        {
            CultivationProfiles = source.CultivationProfileItems.Select(item =>
                item.PersonId == personId ? updated : item).ToArray(),
            Events = source.EventItems.Append(new WorldEventRecord(
                eventId, day.Value, eventType, description, personId)).ToArray()
        };
        var violations = state.ValidateInvariants();
        if (violations.Count > 0)
            throw new InvalidOperationException("重修违反世界不变量：" + string.Join("；", violations));
        return (state, worldEvent);
    }
}
