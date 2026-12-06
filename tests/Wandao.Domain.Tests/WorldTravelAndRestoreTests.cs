using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class WorldTravelAndRestoreTests
{
    private static IntegratedWorldState CreateTravelWorld(int day = 1)
    {
        var people = new[]
        {
            new Person("person-a", "行旅者", SocietyRole.Carrier, "river", "home",
                Energy: 80),
            new Person("person-b", "同行者", SocietyRole.Farmer, "river", "home",
                Energy: 75)
        };
        var society = new SocietyState(day, people,
            [new Household("home", "river", Population: 2, AdultCount: 2,
                EconomicAccountId: null)],
            [
                new Region("river", "河谷"),
                new Region("hill", "青岭"),
                new Region("lake", "镜湖")
            ], [], []);
        var map = new WorldMapState(100, 100,
            [
                new WorldMapNode("node-river", "river", "河谷", 0, 0),
                new WorldMapNode("node-hill", "hill", "青岭", 10, 0),
                new WorldMapNode("node-lake", "lake", "镜湖", 20, 0)
            ],
            [
                new WorldMapRoute("route-rh", "river", "hill", 2, RoadLevel: 3),
                new WorldMapRoute("route-hl", "hill", "lake", 12, RoadLevel: 3)
            ]);
        return new IntegratedWorldState(society, Map: map);
    }

    [Fact]
    public void Cross_region_travel_can_depart_interrupt_resume_and_arrive_from_saved_progress()
    {
        var kernel = new IntegratedWorldKernel(CreateTravelWorld());
        var started = kernel.StartTravel("travel-start", 0, new WorldDay(1),
            "journey-1", ["person-a"], "river", "lake");
        Assert.True(started.Committed, started.RejectionReason);
        Assert.Equal(WorldTravelStatus.Traveling, Assert.Single(started.State.WorldTravelItems).Status);

        var interrupted = kernel.InterruptTravel("travel-interrupt", 1, new WorldDay(1),
            "journey-1", "道路临时封闭");
        Assert.True(interrupted.Committed, interrupted.RejectionReason);
        Assert.Equal(WorldTravelStatus.Interrupted, Assert.Single(interrupted.State.WorldTravelItems).Status);

        var resumed = kernel.ResumeTravel("travel-resume", 2, new WorldDay(1), "journey-1");
        Assert.True(resumed.Committed, resumed.RejectionReason);
        var state = resumed.State;

        var phase = new WorldTravelDailyPhase();
        var dayTwo = phase.ExecuteWithEvents(state,
            new WorldTickContext("journey-day-2", new WorldDay(2), 3)).State;
        dayTwo = dayTwo with { Society = dayTwo.Society with { Day = 2 } };
        Assert.Equal("hill", dayTwo.Society.People.Single(person => person.Id == "person-a").RegionId);
        Assert.Equal(1, dayTwo.WorldTravelItems.Single().CurrentLegIndex);
        Assert.Equal(2, dayTwo.WorldTravelItems.Single().RemainingLegDays);
        Assert.Empty(dayTwo.ValidateInvariants());

        var dayThree = phase.ExecuteWithEvents(dayTwo,
            new WorldTickContext("journey-day-3", new WorldDay(3), 4)).State;
        dayThree = dayThree with { Society = dayThree.Society with { Day = 3 } };
        Assert.Equal(1, dayThree.WorldTravelItems.Single().RemainingLegDays);

        var dayFour = phase.ExecuteWithEvents(dayThree,
            new WorldTickContext("journey-day-4", new WorldDay(4), 5)).State;
        dayFour = dayFour with { Society = dayFour.Society with { Day = 4 } };
        Assert.Equal("lake", dayFour.Society.People.Single(person => person.Id == "person-a").RegionId);
        Assert.Equal(WorldTravelStatus.Arrived, dayFour.WorldTravelItems.Single().Status);
        Assert.Empty(dayFour.ValidateInvariants());
    }

    [Fact]
    public async Task Seven_day_restore_preserves_identity_family_economy_travel_and_cultivation_history()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-travel-save-" + Guid.NewGuid().ToString("N"));
        try
        {
            var initial = CreateTravelWorld(7);
            initial = initial with
            {
                Society = initial.Society with
                {
                    Households = initial.Society.Households.Select(home => home with
                    {
                        EconomicAccountId = "home-cash"
                    }).ToArray()
                },
                EconomicAccounts =
                [
                    new EconomicAccount("home-cash", "home", EconomicAccountKind.Household, "CNY", 80),
                    new EconomicAccount("merchant-cash", "merchant", EconomicAccountKind.Merchant, "CNY", 20)
                ],
                EconomicLedger =
                [
                    new EconomicLedgerEntry("opening-transfer", 1, "home-cash", "merchant-cash",
                        20, "opening_transfer", "fixture")
                ],
                PersonProfiles =
                [
                    new PersonLifeProfile("person-a", PersonSex.Male, BirthDay: 1,
                        SpouseId: "person-b", Employment: EmploymentStatus.Employed, Health: 91),
                    new PersonLifeProfile("person-b", PersonSex.Female, BirthDay: 2,
                        SpouseId: "person-a", Employment: EmploymentStatus.Employed, Health: 88)
                ],
                FamilyUnions =
                [
                    new FamilyUnion("union-1", "person-a", "person-b", "home", 1)
                ],
                CultivationProfiles =
                [
                    new CultivationProfile("person-a", Constitution: 66, Comprehension: 72,
                        Experience: 345, Energy: 61, SpiritStones: 9,
                        Realm: CultivationRealm.Foundation, RealmProgress: 231,
                        RealmStage: 2, LastPracticeDay: 6,
                        Technique: new CultivationTechnique("manual-1", "青霄诀",
                            Tier: 3, Proficiency: 420))
                ]
            };
            initial = WorldTravelEngine.Start(initial, "journey-save", ["person-a"],
                "river", "lake", new WorldDay(7));
            initial = WorldTravelEngine.Interrupt(initial, "journey-save", "暴雨停行");

            var store = new Wandao.Infrastructure.JsonWorldSaveStore(directory);
            var checkpoint = await store.SaveIfDueAsync(initial, 7);
            Assert.NotNull(checkpoint);

            var restored = await store.LoadLatestAsync();
            var state = restored.State;
            Assert.Equal(7, state.Society.Day);
            Assert.Equal(new[] { "person-a", "person-b" },
                state.Society.People.Select(person => person.Id).OrderBy(id => id));
            Assert.Equal("home", state.Society.People.Single(person => person.Id == "person-a").HouseholdId);
            Assert.Equal("person-b", state.PersonProfileItems.Single(item => item.PersonId == "person-a").SpouseId);
            Assert.Equal("person-a", state.FamilyUnionItems.Single().FirstPersonId);
            Assert.Equal(80, state.EconomicAccountItems.Single(item => item.Id == "home-cash").Balance);
            Assert.Equal(20, state.EconomicAccountItems.Single(item => item.Id == "merchant-cash").Balance);
            Assert.Equal("opening-transfer", state.EconomicLedgerItems.Single().Id);
            var profile = state.CultivationProfileItems.Single();
            Assert.Equal(CultivationRealm.Foundation, profile.Realm);
            Assert.Equal(231, profile.RealmProgress);
            Assert.Equal(6, profile.LastPracticeDay);
            Assert.Equal("manual-1", profile.Technique!.Id);
            var travel = state.WorldTravelItems.Single();
            Assert.Equal(WorldTravelStatus.Interrupted, travel.Status);
            Assert.Equal(0, travel.CurrentLegIndex);
            Assert.Equal("river", state.Society.People.Single(person => person.Id == "person-a").RegionId);
            Assert.Empty(state.ValidateInvariants());
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }
}
