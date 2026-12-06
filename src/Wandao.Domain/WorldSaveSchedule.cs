namespace Wandao.Domain;

/// <summary>
/// Save cadence is measured in in-game days, never wall-clock time. Checkpoints form one
/// append-only chain; the policy intentionally exposes no historical-slot restore operation.
/// </summary>
public static class WorldSaveSchedule
{
    public const int IntervalDays = 7;

    public static bool IsCheckpointDay(WorldDay day) =>
        day.Value > 0 && day.Value % IntervalDays == 0;
}

public sealed record WorldSaveCheckpoint(
    string Id, int WorldDay, long WorldRevision, string ContentHash,
    string? PreviousCheckpointId, long Sequence);

public static class WorldSaveCheckpointChain
{
    public static WorldSaveCheckpoint CreateNext(
        WorldDay day, long worldRevision, string contentHash, WorldSaveCheckpoint? latest)
    {
        if (!WorldSaveSchedule.IsCheckpointDay(day))
            throw new InvalidOperationException("仅允许在游戏内每七日的结算点创建存档");
        if (worldRevision < 0) throw new ArgumentOutOfRangeException(nameof(worldRevision));
        if (string.IsNullOrWhiteSpace(contentHash))
            throw new ArgumentException("存档内容校验值不能为空", nameof(contentHash));
        if (latest is not null &&
            (day.Value <= latest.WorldDay || worldRevision <= latest.WorldRevision))
            throw new InvalidOperationException("存档链只允许世界日期和版本严格向前推进");

        var sequence = checked((latest?.Sequence ?? 0) + 1);
        var id = $"world-save:{sequence:D8}:day:{day.Value}";
        return new WorldSaveCheckpoint(
            id, day.Value, worldRevision, contentHash, latest?.Id, sequence);
    }

    public static WorldSaveCheckpoint LatestOnly(IEnumerable<WorldSaveCheckpoint> checkpoints)
    {
        if (checkpoints is null) throw new ArgumentNullException(nameof(checkpoints));
        var ordered = checkpoints.OrderBy(item => item.Sequence).ToArray();
        if (ordered.Length == 0) throw new InvalidOperationException("没有可恢复的世界存档");
        for (var index = 0; index < ordered.Length; index++)
        {
            var item = ordered[index];
            if (item.Sequence != index + 1 ||
                item.WorldDay <= 0 ||
                item.WorldDay % WorldSaveSchedule.IntervalDays != 0 ||
                (index == 0 && item.PreviousCheckpointId is not null) ||
                (index > 0 && (item.PreviousCheckpointId != ordered[index - 1].Id ||
                    item.WorldDay <= ordered[index - 1].WorldDay ||
                    item.WorldRevision <= ordered[index - 1].WorldRevision)))
                throw new InvalidOperationException("世界存档链损坏、周期错误或发生回溯");
        }
        return ordered[^1];
    }
}
