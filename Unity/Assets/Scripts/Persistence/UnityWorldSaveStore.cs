using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using Newtonsoft.Json;
using Newtonsoft.Json.Converters;
using Wandao.Domain;
using UnityEngine;

namespace Wandao.UnityRuntime.Persistence
{
    /// <summary>
    /// Append-only Unity file store. All state bytes live under Application.persistentDataPath;
    /// a constructor accepting an explicit root keeps the implementation testable in Editor tools.
    /// </summary>
    public sealed class UnityWorldSaveStore
    {
        private readonly string _directory;
        private readonly object _gate = new object();
        private readonly JsonSerializerSettings _json = CreateSettings();

        public UnityWorldSaveStore()
            : this(Path.Combine(Application.persistentDataPath, "Wandao", "WorldSaves"))
        {
        }

        public UnityWorldSaveStore(string directory)
        {
            if (string.IsNullOrWhiteSpace(directory))
                throw new ArgumentException("存档目录不能为空", nameof(directory));
            _directory = Path.GetFullPath(directory);
        }

        public bool HasAnyCheckpoints
        {
            get
            {
                lock (_gate)
                    return Directory.Exists(_directory) &&
                        Directory.GetFiles(_directory, "checkpoint-*.json").Length > 0;
            }
        }

        public WorldSaveCheckpoint SaveIfDue(IntegratedWorldState state, long worldRevision)
        {
            if (state == null) throw new ArgumentNullException(nameof(state));
            lock (_gate)
            {
                Directory.CreateDirectory(_directory);
                var archives = ReadAll();
                var latest = archives.Count == 0 ? null :
                    WorldSaveCheckpointChain.LatestOnly(archives.Select(x => x.Checkpoint));

                if (latest != null && (state.Society.Day < latest.WorldDay ||
                    worldRevision < latest.WorldRevision))
                    throw new InvalidOperationException("存档请求早于最新检查点，拒绝世界回溯");

                var day = new WorldDay(state.Society.Day);
                if (!WorldSaveSchedule.IsCheckpointDay(day)) return null;

                if (latest != null && state.Society.Day == latest.WorldDay)
                {
                    if (worldRevision == latest.WorldRevision) return latest;
                    throw new InvalidOperationException("同一世界日已经生成检查点，不允许覆盖或分叉");
                }

                var violations = state.ValidateInvariants();
                if (violations.Count > 0)
                    throw new InvalidOperationException("存档状态违反世界不变量：" + string.Join("；", violations));

                var payload = JsonConvert.SerializeObject(state, Formatting.None, _json);
                var hash = Sha256(payload);
                var checkpoint = WorldSaveCheckpointChain.CreateNext(day, worldRevision, hash, latest);
                var envelope = new WorldSaveEnvelopeDto
                {
                    formatVersion = WorldSaveEnvelopeDto.CurrentFormatVersion,
                    domainSchemaVersion = state.SchemaVersion,
                    checkpointId = checkpoint.Id,
                    worldDay = checkpoint.WorldDay,
                    worldRevision = checkpoint.WorldRevision,
                    sequence = checkpoint.Sequence,
                    previousCheckpointId = checkpoint.PreviousCheckpointId,
                    stateSha256 = hash,
                    worldState = stateDto
                };
                var bytes = Encoding.UTF8.GetBytes(JsonConvert.SerializeObject(envelope, Formatting.None));
                var path = Path.Combine(_directory, "checkpoint-" + checkpoint.Sequence.ToString("D8") + ".json");
                var temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
                try
                {
                    using (var stream = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write,
                        FileShare.None, 65536, FileOptions.WriteThrough))
                    {
                        stream.Write(bytes, 0, bytes.Length);
                        stream.Flush(true);
                    }
                    File.Move(temporary, path);
                }
                finally
                {
                    if (File.Exists(temporary)) File.Delete(temporary);
                }
                return checkpoint;
            }
        }

        public WorldSaveLoadResult LoadLatest()
        {
            lock (_gate)
            {
                var archives = ReadAll();
                if (archives.Count == 0) throw new InvalidOperationException("没有可恢复的世界存档");
                var latest = WorldSaveCheckpointChain.LatestOnly(archives.Select(x => x.Checkpoint));
                var archive = archives.Single(x => x.Checkpoint.Id == latest.Id);
                var violations = archive.State.ValidateInvariants();
                if (violations.Count > 0)
                    throw new InvalidDataException("最新存档违反世界不变量：" + string.Join("；", violations));
                return new WorldSaveLoadResult(archive.Checkpoint, archive.State);
            }
        }

        private List<WorldSaveLoadResult> ReadAll()
        {
            if (!Directory.Exists(_directory)) return new List<WorldSaveLoadResult>();
            var files = Directory.GetFiles(_directory, "checkpoint-*.json")
                .OrderBy(x => x, StringComparer.Ordinal).ToArray();
            var results = new List<WorldSaveLoadResult>(files.Length);
            foreach (var file in files)
            {
                var envelope = JsonConvert.DeserializeObject<WorldSaveEnvelopeDto>(
                    File.ReadAllText(file, Encoding.UTF8));
                if (envelope == null) throw new InvalidDataException("存档文件为空：" + Path.GetFileName(file));
                if (envelope.formatVersion != WorldSaveEnvelopeDto.CurrentFormatVersion)
                    throw new InvalidDataException("不支持的存档格式版本：" + envelope.formatVersion);
                if (envelope.worldState == null)
                    throw new InvalidDataException("存档缺少世界状态 DTO：" + envelope.checkpointId);
                var payload = JsonConvert.SerializeObject(envelope.worldState, Formatting.None, _json);
                if (!StringComparer.Ordinal.Equals(Sha256(payload), envelope.stateSha256))
                    throw new InvalidDataException("存档 SHA-256 校验失败：" + envelope.checkpointId);

                var state = envelope.worldState.ToDomain(JsonSerializer.Create(_json));
                if (state == null) throw new InvalidDataException("无法反序列化世界状态：" + envelope.checkpointId);
                if (state.SchemaVersion != envelope.domainSchemaVersion ||
                    state.Society.Day != envelope.worldDay)
                    throw new InvalidDataException("存档 DTO 元数据与世界状态不一致：" + envelope.checkpointId);

                var checkpoint = new WorldSaveCheckpoint(envelope.checkpointId, envelope.worldDay,
                    envelope.worldRevision, envelope.stateSha256, envelope.previousCheckpointId, envelope.sequence);
                results.Add(new WorldSaveLoadResult(checkpoint, state));
            }
            return results.OrderBy(x => x.Checkpoint.Sequence).ToList();
        }

        private static string Sha256(string value)
        {
            using (var sha = SHA256.Create())
            {
                var bytes = sha.ComputeHash(Encoding.UTF8.GetBytes(value));
                var builder = new StringBuilder(bytes.Length * 2);
                foreach (var item in bytes) builder.Append(item.ToString("x2"));
                return builder.ToString();
            }
        }

        private static JsonSerializerSettings CreateSettings()
        {
            var settings = new JsonSerializerSettings
            {
                TypeNameHandling = TypeNameHandling.None,
                MetadataPropertyHandling = MetadataPropertyHandling.Ignore,
                ObjectCreationHandling = ObjectCreationHandling.Replace,
                MissingMemberHandling = MissingMemberHandling.Ignore,
                ReferenceLoopHandling = ReferenceLoopHandling.Error
            };
            settings.Converters.Add(new StringEnumConverter());
            return settings;
        }
    }
}
