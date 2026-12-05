using System;
using Newtonsoft.Json;
using Newtonsoft.Json.Linq;
using Wandao.Domain;

namespace Wandao.UnityRuntime.Persistence
{
    /// <summary>
    /// Explicit, versioned world DTO. Every top-level domain ledger is named independently;
    /// JToken values keep the persistence contract decoupled from Unity's field serializer while
    /// retaining nested dictionaries, enum keys, records and collections without lossy flattening.
    /// </summary>
    [Serializable]
    public sealed class WorldStateDto
    {
        public JToken society;
        public JToken land;
        public JToken buildings;
        public JToken projects;
        public JToken stocks;
        public JToken health;
        public JToken contractors;
        public JToken events;
        public JToken schemaVersion;
        public JToken map;
        public JToken environment;
        public JToken economicAccounts;
        public JToken economicLedger;
        public JToken economicInventories;
        public JToken marketOrders;
        public JToken landLeases;
        public JToken economicDebts;
        public JToken cultivationProfiles;
        public JToken taskAssignments;
        public JToken personProfiles;
        public JToken familyUnions;
        public JToken inheritanceRecords;
        public JToken employmentContracts;
        public JToken laborMarkets;
        public JToken medicalTreatments;
        public JToken migrationRecords;
        public JToken inheritedInventories;
        public JToken worldTravels;

        public static WorldStateDto FromDomain(IntegratedWorldState state, JsonSerializer serializer)
        {
            if (state == null) throw new ArgumentNullException(nameof(state));
            if (serializer == null) throw new ArgumentNullException(nameof(serializer));
            var root = JObject.FromObject(state, serializer);
            return new WorldStateDto
            {
                society = root["Society"],
                land = root["Land"],
                buildings = root["Buildings"],
                projects = root["Projects"],
                stocks = root["Stocks"],
                health = root["Health"],
                contractors = root["Contractors"],
                events = root["Events"],
                schemaVersion = root["SchemaVersion"],
                map = root["Map"],
                environment = root["Environment"],
                economicAccounts = root["EconomicAccounts"],
                economicLedger = root["EconomicLedger"],
                economicInventories = root["EconomicInventories"],
                marketOrders = root["MarketOrders"],
                landLeases = root["LandLeases"],
                economicDebts = root["EconomicDebts"],
                cultivationProfiles = root["CultivationProfiles"],
                taskAssignments = root["TaskAssignments"],
                personProfiles = root["PersonProfiles"],
                familyUnions = root["FamilyUnions"],
                inheritanceRecords = root["InheritanceRecords"],
                employmentContracts = root["EmploymentContracts"],
                laborMarkets = root["LaborMarkets"],
                medicalTreatments = root["MedicalTreatments"],
                migrationRecords = root["MigrationRecords"],
                inheritedInventories = root["InheritedInventories"],
                worldTravels = root["WorldTravels"]
            };
        }

        public IntegratedWorldState ToDomain(JsonSerializer serializer)
        {
            if (serializer == null) throw new ArgumentNullException(nameof(serializer));
            var root = new JObject
            {
                ["Society"] = society,
                ["Land"] = land,
                ["Buildings"] = buildings,
                ["Projects"] = projects,
                ["Stocks"] = stocks,
                ["Health"] = health,
                ["Contractors"] = contractors,
                ["Events"] = events,
                ["SchemaVersion"] = schemaVersion,
                ["Map"] = map,
                ["Environment"] = environment,
                ["EconomicAccounts"] = economicAccounts,
                ["EconomicLedger"] = economicLedger,
                ["EconomicInventories"] = economicInventories,
                ["MarketOrders"] = marketOrders,
                ["LandLeases"] = landLeases,
                ["EconomicDebts"] = economicDebts,
                ["CultivationProfiles"] = cultivationProfiles,
                ["TaskAssignments"] = taskAssignments,
                ["PersonProfiles"] = personProfiles,
                ["FamilyUnions"] = familyUnions,
                ["InheritanceRecords"] = inheritanceRecords,
                ["EmploymentContracts"] = employmentContracts,
                ["LaborMarkets"] = laborMarkets,
                ["MedicalTreatments"] = medicalTreatments,
                ["MigrationRecords"] = migrationRecords,
                ["InheritedInventories"] = inheritedInventories,
                ["WorldTravels"] = worldTravels
            };
            return root.ToObject<IntegratedWorldState>(serializer);
        }
    }

    /// <summary>
    /// Stable outer save contract. formatVersion governs envelope/DTO migrations;
    /// domainSchemaVersion governs the versioned domain state fields.
    /// </summary>
    [Serializable]
    public sealed class WorldSaveEnvelopeDto
    {
        public int formatVersion = CurrentFormatVersion;
        public int domainSchemaVersion;
        public string checkpointId;
        public int worldDay;
        public long worldRevision;
        public long sequence;
        public string previousCheckpointId;
        public string stateSha256;
        public WorldStateDto worldState;

        public const int CurrentFormatVersion = 1;
    }

    public sealed class WorldSaveLoadResult
    {
        public readonly WorldSaveCheckpoint Checkpoint;
        public readonly IntegratedWorldState State;

        public WorldSaveLoadResult(WorldSaveCheckpoint checkpoint, IntegratedWorldState state)
        {
            Checkpoint = checkpoint ?? throw new ArgumentNullException(nameof(checkpoint));
            State = state ?? throw new ArgumentNullException(nameof(state));
        }
    }
}
