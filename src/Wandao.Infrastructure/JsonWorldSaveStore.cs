using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using Wandao.Domain;

namespace Wandao.Infrastructure;

public sealed record WorldSaveArchive(WorldSaveCheckpoint Checkpoint, IntegratedWorldState State)
{
    public const int CurrentSchemaVersion = 1;
    public const string CurrentRulesetVersion = "1.0.0";

    public int SchemaVersion { get; init; } = CurrentSchemaVersion;
    public string RulesetVersion { get; init; } = CurrentRulesetVersion;
}

/// <summary>
/// Append-only local JSON checkpoint store. It writes only on in-game seven-day boundaries,
/// atomically renames completed files, validates the entire chain and exposes only the latest save.
/// </summary>
public sealed class JsonWorldSaveStore : IWorldSaveStore
{
    private readonly string _directory;
    private readonly SemaphoreSlim _gate = new(1, 1);
    private readonly JsonSerializerOptions _json = CreateJsonOptions();

    public JsonWorldSaveStore(string directory)
    {
        if (string.IsNullOrWhiteSpace(directory))
            throw new ArgumentException("存档目录不能为空", nameof(directory));
        _directory = Path.GetFullPath(directory);
    }

    public async Task<WorldSaveCheckpoint?> SaveIfDueAsync(
        IntegratedWorldState state, long worldRevision, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(state);
        await _gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            Directory.CreateDirectory(_directory);
            var archives = await ReadAllAsync(cancellationToken).ConfigureAwait(false);
            var latest = archives.Count == 0 ? null :
                WorldSaveCheckpointChain.LatestOnly(archives.Select(item => item.Checkpoint));

            if (latest is not null && (state.Society.Day < latest.WorldDay ||
                worldRevision < latest.WorldRevision))
                throw new InvalidOperationException("存档请求早于最新检查点，拒绝世界回溯");
            if (!WorldSaveSchedule.IsCheckpointDay(new WorldDay(state.Society.Day)))
                return null;
            if (latest is not null && state.Society.Day == latest.WorldDay)
            {
                if (worldRevision == latest.WorldRevision) return latest;
                throw new InvalidOperationException("同一世界日已经生成检查点，不允许覆盖或分叉");
            }

            var violations = state.ValidateInvariants();
            if (violations.Count > 0)
                throw new InvalidOperationException("存档状态违反世界不变量：" + string.Join("；", violations));

            var stateBytes = JsonSerializer.SerializeToUtf8Bytes(state, _json);
            var hash = Convert.ToHexString(SHA256.HashData(stateBytes));
            var checkpoint = WorldSaveCheckpointChain.CreateNext(
                new WorldDay(state.Society.Day), worldRevision, hash, latest);
            var archiveBytes = JsonSerializer.SerializeToUtf8Bytes(
                new WorldSaveArchive(checkpoint, state), _json);
            var path = Path.Combine(_directory, $"checkpoint-{checkpoint.Sequence:D8}.json");
            var temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                await using (var stream = new FileStream(
                    temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                    64 * 1024, FileOptions.Asynchronous | FileOptions.WriteThrough))
                {
                    await stream.WriteAsync(archiveBytes, cancellationToken).ConfigureAwait(false);
                    await stream.FlushAsync(cancellationToken).ConfigureAwait(false);
                    stream.Flush(true);
                }
                File.Move(temporary, path, false);
            }
            finally
            {
                if (File.Exists(temporary)) File.Delete(temporary);
            }
            return checkpoint;
        }
        finally
        {
            _gate.Release();
        }
    }

    public async Task<WorldSaveArchive> LoadLatestAsync(CancellationToken cancellationToken = default)
    {
        await _gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            var archives = await ReadAllAsync(cancellationToken).ConfigureAwait(false);
            if (archives.Count == 0) throw new InvalidOperationException("没有可恢复的世界存档");
            var latest = WorldSaveCheckpointChain.LatestOnly(archives.Select(item => item.Checkpoint));
            var archive = archives.Single(item => item.Checkpoint.Id == latest.Id);
            ValidateArchive(archive);
            var violations = archive.State.ValidateInvariants();
            if (violations.Count > 0)
                throw new InvalidOperationException("最新存档违反世界不变量：" + string.Join("；", violations));
            return archive;
        }
        finally
        {
            _gate.Release();
        }
    }

    private async Task<List<WorldSaveArchive>> ReadAllAsync(CancellationToken cancellationToken)
    {
        if (!Directory.Exists(_directory)) return [];
        var paths = Directory.GetFiles(_directory, "checkpoint-*.json")
            .OrderBy(path => path, StringComparer.Ordinal).ToArray();
        var result = new List<WorldSaveArchive>(paths.Length);
        foreach (var path in paths)
        {
            await using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read,
                64 * 1024, FileOptions.Asynchronous | FileOptions.SequentialScan);
            var archive = await JsonSerializer.DeserializeAsync<WorldSaveArchive>(
                stream, _json, cancellationToken).ConfigureAwait(false)
                ?? throw new InvalidDataException("存档文件为空：" + Path.GetFileName(path));
            ValidateArchive(archive);
            result.Add(archive);
        }
        return result.OrderBy(item => item.Checkpoint.Sequence).ToList();
    }

    private void ValidateArchive(WorldSaveArchive archive)
    {
        if (archive.SchemaVersion != WorldSaveArchive.CurrentSchemaVersion)
            throw new InvalidDataException(
                $"不支持的存档Schema版本：{archive.SchemaVersion}，当前支持 {WorldSaveArchive.CurrentSchemaVersion}");
        if (!StringComparer.Ordinal.Equals(
            archive.RulesetVersion, WorldSaveArchive.CurrentRulesetVersion))
            throw new InvalidDataException(
                $"存档规则版本不兼容：{archive.RulesetVersion}");

        var bytes = JsonSerializer.SerializeToUtf8Bytes(archive.State, _json);
        var hash = Convert.ToHexString(SHA256.HashData(bytes));
        if (!StringComparer.Ordinal.Equals(hash, archive.Checkpoint.ContentHash))
            throw new InvalidDataException("存档内容校验失败：" + archive.Checkpoint.Id);
        if (archive.State.Society.Day != archive.Checkpoint.WorldDay)
            throw new InvalidDataException("存档世界日与检查点元数据不一致");
    }

    private static JsonSerializerOptions CreateJsonOptions()
    {
        var options = new JsonSerializerOptions
        {
            PropertyNameCaseInsensitive = true,
            WriteIndented = false
        };
        options.Converters.Add(new JsonStringEnumConverter());
        return options;
    }
}
