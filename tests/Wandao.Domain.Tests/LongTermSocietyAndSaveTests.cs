using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class LongTermSocietyAndSaveTests
{
    [Fact]
    public void Household_population_is_materialized_once_as_stable_individual_records()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(1, [], 
                [new Household("home", "river", Population: 8, Grain: 100,
                    ChildCount: 2, AdultCount: 5, ElderCount: 1)],
                [new Region("river", "河谷")], [], []));

        var first = HouseholdPopulationIdentityMigration.Materialize(initial, 1, "migration-1");
        var second = HouseholdPopulationIdentityMigration.Materialize(first.State, 2, "migration-2");

        Assert.Equal(8, first.State.Society.People.Count(person => person.Active && person.HouseholdId == "home"));
        Assert.Equal(8, first.State.PersonProfileItems.Count);
        Assert.Equal(8, first.State.Society.People.Select(person => person.Id).Distinct().Count());
        Assert.Equal(2, first.State.PersonProfileItems.Count(profile => profile.Stage == LifeStage.Child));
        Assert.Equal(1, first.State.PersonProfileItems.Count(profile => profile.Stage == LifeStage.Elder));
        Assert.Empty(second.Events);
        Assert.Equal(first.State.Society.People.Select(person => person.Id),
            second.State.Society.People.Select(person => person.Id));
    }

    [Fact]
    public void Thirty_day_population_employment_household_asset_and_regional_economy_ledgers_remain_balanced()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(1,
                [
                    new Person("worker", "农户", SocietyRole.Farmer, "river", "home",
                        Skill: 5, Energy: 80,
                        Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Agriculture] = 8 },
                        EconomicAccountId: "worker-cash")
                ],
                [new Household("home", "river", Population: 3, Grain: 1000,
                    Farmland: 2, AgeYears: 30, AdultCount: 3)],
                [new Region("river", "河谷", TreasuryAccountId: "treasury", FiscalExpenseAccountId: "expense")], [], []),
            Land: [new LandParcel("field", "river", 2, 80, "home")],
            EconomicAccounts:
            [
                new EconomicAccount("treasury", "地区财政", EconomicAccountKind.Government, "CNY", 10000),
                new EconomicAccount("expense", "财政支出", EconomicAccountKind.Business, "CNY", 0),
                new EconomicAccount("worker-cash", "农户账户", EconomicAccountKind.Household, "CNY", 0)
            ]);

        var state = initial;
        for (var day = 1; day <= 30; day++)
        {
            state = new PopulationDailyPhase().Execute(state,
                new WorldTickContext($"long-population-{day}", new WorldDay(day), day - 1));
            state = new SocietyDynamicsDailyPhase().Execute(state,
                new WorldTickContext($"long-society-{day}", new WorldDay(day), day));
            state = state with { Society = state.Society with { Day = day } };
            var home = Assert.Single(state.Society.Households);
            Assert.Equal(home.Population, state.Society.People.Count(person =>
                person.Active && person.HouseholdId == home.Id));
            Assert.Equal(home.Population,
                state.Society.People.Count(person => person.Active && person.HouseholdId == home.Id));
            Assert.Empty(state.ValidateInvariants());
        }

        Assert.Equal(3, state.Society.Households.Single().Population);
        Assert.Equal(910, state.Society.Households.Single().Grain);
        Assert.Equal(10000, state.EconomicAccountItems.Sum(account => account.Balance));
        Assert.Single(state.EmploymentContractItems, contract => contract.Active);
        Assert.Equal(3, state.LaborMarketItems.Single().LaborSupply);
        Assert.Equal(1, state.LaborMarketItems.Single().Employed);
        Assert.Equal(30, state.EconomicLedgerItems.Count(entry => entry.EntryType == "daily_wage"));
    }

    [Fact]
    public void Seven_day_checkpoint_chain_is_monotonic_and_exposes_latest_only()
    {
        Assert.False(WorldSaveSchedule.IsCheckpointDay(new WorldDay(6)));
        Assert.True(WorldSaveSchedule.IsCheckpointDay(new WorldDay(7)));
        Assert.True(WorldSaveSchedule.IsCheckpointDay(new WorldDay(14)));

        var first = WorldSaveCheckpointChain.CreateNext(new WorldDay(7), 7, "hash-7", null);
        var second = WorldSaveCheckpointChain.CreateNext(new WorldDay(14), 14, "hash-14", first);

        Assert.Equal(first.Id, second.PreviousCheckpointId);
        Assert.Equal(2, second.Sequence);
        Assert.Equal(second, WorldSaveCheckpointChain.LatestOnly([first, second]));
        Assert.Throws<InvalidOperationException>(() =>
            WorldSaveCheckpointChain.CreateNext(new WorldDay(7), 15, "rewind", second));
        Assert.Throws<InvalidOperationException>(() =>
            WorldSaveCheckpointChain.CreateNext(new WorldDay(15), 15, "off-cycle", second));
    }

    [Fact]
    public void Reincarnation_is_major_reset_with_optional_single_technique_inheritance()
    {
        var technique = new CultivationTechnique("sword", "青霄剑诀", Tier: 4, Proficiency: 900);
        var initial = new IntegratedWorldState(
            new SocietyState(20, [new Person("p", "修士", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p", Constitution: 80, Comprehension: 90,
                    Experience: 5000, Energy: 70, SpiritStones: 12,
                    Realm: CultivationRealm.GoldenCore, RealmProgress: 900,
                    RealmStage: 2, DailyExperience: 80, LastPracticeDay: 20,
                    InsightCount: 8, Technique: technique, Techniques: [technique])
            ]);

        var rebuilt = CultivationRebuildEngine.Reincarnate(
            initial, "p", new WorldDay(21), inheritedTechniqueId: "sword");
        var profile = Assert.Single(rebuilt.State.CultivationProfileItems);

        Assert.Equal(CultivationRealm.Mortal, profile.Realm);
        Assert.Equal(0, profile.RealmProgress);
        Assert.Equal(0, profile.RealmStage);
        Assert.Equal(0, profile.Constitution);
        Assert.Equal(0, profile.Comprehension);
        Assert.Equal("sword", profile.Technique!.Id);
        Assert.Equal("转生传承", profile.Technique.Source);
        Assert.Equal(70, profile.Energy);
        Assert.Equal(12, profile.SpiritStones);
        Assert.Equal(20, rebuilt.State.Society.Day);
        Assert.Equal("cultivation_reincarnated", rebuilt.Event.EventType);
    }

    [Fact]
    public void Dispersal_resets_cultivation_progress_but_preserves_foundation_and_techniques()
    {
        var technique = new CultivationTechnique("basic", "基础功法", Proficiency: 300);
        var initial = new IntegratedWorldState(
            new SocietyState(20, [new Person("p", "修士", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p", Constitution: 60, Comprehension: 70,
                    Experience: 400, Realm: CultivationRealm.Foundation,
                    RealmProgress: 200, RealmStage: 1, Technique: technique,
                    Techniques: [technique], LastPracticeDay: 20)
            ]);

        var rebuilt = CultivationRebuildEngine.DisperseAndRebuild(initial, "p", new WorldDay(21));
        var profile = Assert.Single(rebuilt.State.CultivationProfileItems);

        Assert.Equal(CultivationRealm.Mortal, profile.Realm);
        Assert.Equal(0, profile.RealmProgress);
        Assert.Equal(0, profile.RealmStage);
        Assert.Equal(60, profile.Constitution);
        Assert.Equal(70, profile.Comprehension);
        Assert.Equal(400, profile.Experience);
        Assert.Equal("basic", profile.Technique!.Id);
        Assert.Equal("cultivation_dispersed", rebuilt.Event.EventType);
    }
    [Fact]
    public async Task Json_save_store_persists_only_seven_day_checkpoints_and_restores_latest()
    {
        var directory = Path.Combine(Path.GetTempPath(), "wandao-save-test-" + Guid.NewGuid().ToString("N"));
        try
        {
            var store = new Wandao.Infrastructure.JsonWorldSaveStore(directory);
            var daySix = new IntegratedWorldState(
                new SocietyState(6, [], [], [new Region("river", "河谷")], [], []));
            Assert.Null(await store.SaveIfDueAsync(daySix, 6));

            var daySeven = daySix with { Society = daySix.Society with { Day = 7 } };
            var first = await store.SaveIfDueAsync(daySeven, 7);
            Assert.NotNull(first);
            Assert.Equal(7, first!.WorldDay);
            Assert.Equal(first, await store.SaveIfDueAsync(daySeven, 7));

            var dayFourteen = daySeven with { Society = daySeven.Society with { Day = 14 } };
            var second = await store.SaveIfDueAsync(dayFourteen, 14);
            Assert.NotNull(second);
            Assert.Equal(first.Id, second!.PreviousCheckpointId);

            var restored = await store.LoadLatestAsync();
            Assert.Equal(14, restored.State.Society.Day);
            Assert.Equal(second.Id, restored.Checkpoint.Id);
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                store.SaveIfDueAsync(daySeven, 15));
        }
        finally
        {
            if (Directory.Exists(directory)) Directory.Delete(directory, recursive: true);
        }
    }

}
