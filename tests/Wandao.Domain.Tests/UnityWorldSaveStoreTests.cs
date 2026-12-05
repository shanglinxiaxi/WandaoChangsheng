using System;
using System.IO;
using System.Linq;
using Wandao.Domain;
using Wandao.UnityRuntime.Persistence;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class UnityWorldSaveStoreTests
{
    [Fact]
    public void Versioned_dto_round_trip_preserves_every_required_world_identity_and_travel_field()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-unity-store-" + Guid.NewGuid().ToString("N"));
        try
        {
            var state = CreateState();
            state = WorldTravelEngine.Start(state, "journey-unity-save", ["person-1"],
                "river", "lake", new WorldDay(7));
            state = WorldTravelEngine.Interrupt(state, "journey-unity-save", "暴雨停行");

            var store = new UnityWorldSaveStore(directory);
            Assert.Null(store.SaveIfDue(state with
            {
                Society = state.Society with { Day = 6 }
            }, 6));
            var checkpoint = store.SaveIfDue(state, 7);
            Assert.NotNull(checkpoint);

            var restored = store.LoadLatest();
            Assert.Equal(7, restored.State.Society.Day);
            Assert.Equal("person-1", restored.State.Society.People.Single().Id);
            Assert.Equal("home-1", restored.State.Society.People.Single().HouseholdId);
            Assert.Equal("person-1", restored.State.PersonProfileItems.Single().PersonId);
            Assert.Equal("person-1", restored.State.CultivationProfileItems.Single().PersonId);
            Assert.Equal(CultivationRealm.Foundation, restored.State.CultivationProfileItems.Single().Realm);
            Assert.Equal("technique-1", restored.State.CultivationProfileItems.Single().Technique!.Id);
            Assert.Equal(80, restored.State.EconomicAccountItems.Single(item => item.Id == "home-cash").Balance);
            Assert.Equal(20, restored.State.EconomicAccountItems.Single(item => item.Id == "merchant-cash").Balance);
            Assert.Equal("ledger-1", restored.State.EconomicLedgerItems.Single().Id);
            Assert.Equal(WorldTravelStatus.Interrupted, restored.State.WorldTravelItems.Single().Status);
            Assert.Equal(0, restored.State.WorldTravelItems.Single().CurrentLegIndex);
            Assert.Empty(restored.State.ValidateInvariants());
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, true);
        }
    }

    [Fact]
    public void Corrupted_world_payload_is_rejected_instead_of_creating_a_replacement_world()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-unity-corrupt-" + Guid.NewGuid().ToString("N"));
        try
        {
            var store = new UnityWorldSaveStore(directory);
            store.SaveIfDue(CreateState(), 7);
            var file = Directory.GetFiles(directory, "checkpoint-*.json").Single();
            var json = File.ReadAllText(file);
            var marker = "\"stateSha256\":\"";
            var index = json.IndexOf(marker, StringComparison.Ordinal);
            Assert.True(index >= 0);
            var hashIndex = index + marker.Length;
            var replacement = json.Substring(0, hashIndex) +
                (json[hashIndex] == '0' ? '1' : '0') + json.Substring(hashIndex + 1);
            File.WriteAllText(file, replacement);

            Assert.Throws<InvalidDataException>(() => store.LoadLatest());
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, true);
        }
    }

    private static IntegratedWorldState CreateState()
    {
        var society = new SocietyState(7,
            [new Person("person-1", "行旅者", SocietyRole.Carrier, "river", "home-1",
                Energy: 80, EconomicAccountId: "home-cash")],
            [new Household("home-1", "river", Population: 1, AdultCount: 1,
                EconomicAccountId: "home-cash")],
            [new Region("river", "河谷"), new Region("lake", "镜湖")], [], []);
        var map = new WorldMapState(100, 100,
            [
                new WorldMapNode("node-river", "river", "河谷", 0, 0),
                new WorldMapNode("node-lake", "lake", "镜湖", 10, 0)
            ],
            [new WorldMapRoute("route-rl", "river", "lake", 2, RoadLevel: 3)]);
        return new IntegratedWorldState(society,
            Map: map,
            EconomicAccounts:
            [
                new EconomicAccount("home-cash", "home-1", EconomicAccountKind.Household, "CNY", 80),
                new EconomicAccount("merchant-cash", "merchant", EconomicAccountKind.Merchant, "CNY", 20)
            ],
            EconomicLedger:
            [
                new EconomicLedgerEntry("ledger-1", 1, "home-cash", "merchant-cash",
                    20, "opening_transfer", "fixture")
            ],
            PersonProfiles:
            [
                new PersonLifeProfile("person-1", PersonSex.Male, BirthDay: 1,
                    Employment: EmploymentStatus.Employed, Health: 90)
            ],
            CultivationProfiles:
            [
                new CultivationProfile("person-1", Constitution: 70, Comprehension: 80,
                    Experience: 300, Energy: 60, SpiritStones: 12,
                    Realm: CultivationRealm.Foundation, RealmProgress: 250,
                    RealmStage: 1, LastPracticeDay: 6,
                    Technique: new CultivationTechnique("technique-1", "青霄诀", Tier: 3, Proficiency: 400))
            ]);
    }
}
