using System.Text.Json.Nodes;
using Wandao.Domain;
using Wandao.Infrastructure;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldSaveArchiveVersionTests
{
    [Fact]
    public async Task Save_and_load_persist_current_schema_and_ruleset_versions()
    {
        var directory = CreateTemporaryDirectory();
        try
        {
            var store = new JsonWorldSaveStore(directory);
            var state = CreateCheckpointState();

            var checkpoint = await store.SaveIfDueAsync(state, worldRevision: 7);
            Assert.NotNull(checkpoint);

            var path = Path.Combine(directory, "checkpoint-00000001.json");
            var archive = JsonNode.Parse(await File.ReadAllTextAsync(path))!;
            Assert.Equal(WorldSaveArchive.CurrentSchemaVersion, (int)archive["SchemaVersion"]!);
            Assert.Equal(WorldSaveArchive.CurrentRulesetVersion, (string)archive["RulesetVersion"]!);

            var loaded = await store.LoadLatestAsync();
            Assert.Equal(WorldSaveArchive.CurrentSchemaVersion, loaded.SchemaVersion);
            Assert.Equal(WorldSaveArchive.CurrentRulesetVersion, loaded.RulesetVersion);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public async Task Versionless_schema_one_archive_uses_compatibility_defaults()
    {
        var directory = CreateTemporaryDirectory();
        try
        {
            var store = new JsonWorldSaveStore(directory);
            await store.SaveIfDueAsync(CreateCheckpointState(), worldRevision: 7);

            var path = Path.Combine(directory, "checkpoint-00000001.json");
            var archive = (JsonObject)JsonNode.Parse(await File.ReadAllTextAsync(path))!;
            archive.Remove("SchemaVersion");
            archive.Remove("RulesetVersion");
            await File.WriteAllTextAsync(path, archive.ToJsonString());

            var loaded = await store.LoadLatestAsync();

            Assert.Equal(WorldSaveArchive.CurrentSchemaVersion, loaded.SchemaVersion);
            Assert.Equal(WorldSaveArchive.CurrentRulesetVersion, loaded.RulesetVersion);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public async Task Load_rejects_unknown_future_schema_version()
    {
        var directory = CreateTemporaryDirectory();
        try
        {
            var store = new JsonWorldSaveStore(directory);
            await store.SaveIfDueAsync(CreateCheckpointState(), worldRevision: 7);

            var path = Path.Combine(directory, "checkpoint-00000001.json");
            var archive = (JsonObject)JsonNode.Parse(await File.ReadAllTextAsync(path))!;
            archive["SchemaVersion"] = WorldSaveArchive.CurrentSchemaVersion + 1;
            await File.WriteAllTextAsync(path, archive.ToJsonString());

            var error = await Assert.ThrowsAsync<InvalidDataException>(() => store.LoadLatestAsync());
            Assert.Contains("不支持的存档Schema版本", error.Message);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    [Fact]
    public async Task Load_rejects_unknown_ruleset_version()
    {
        var directory = CreateTemporaryDirectory();
        try
        {
            var store = new JsonWorldSaveStore(directory);
            await store.SaveIfDueAsync(CreateCheckpointState(), worldRevision: 7);

            var path = Path.Combine(directory, "checkpoint-00000001.json");
            var archive = (JsonObject)JsonNode.Parse(await File.ReadAllTextAsync(path))!;
            archive["RulesetVersion"] = "future-unverified";
            await File.WriteAllTextAsync(path, archive.ToJsonString());

            var error = await Assert.ThrowsAsync<InvalidDataException>(() => store.LoadLatestAsync());
            Assert.Contains("存档规则版本不兼容", error.Message);
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

    private static IntegratedWorldState CreateCheckpointState() =>
        new(new SocietyState(7, [], [], [new Region("river", "河谷")], [], []));

    private static string CreateTemporaryDirectory() =>
        Path.Combine(Path.GetTempPath(), "wandao-versioned-save-" + Guid.NewGuid().ToString("N"));
}
