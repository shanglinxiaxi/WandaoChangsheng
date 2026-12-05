using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class CultivationDailyPhaseTests
{
    [Fact]
    public void Auto_cultivation_restores_energy_practices_and_records_deterministic_insight()
    {
        var technique = new CultivationTechnique("basic-qi", "引气诀", Tier: 1);
        var initial = new IntegratedWorldState(
            new SocietyState(1,
                [new Person("p1", "修士", SocietyRole.Official, "river", Level: 1)],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p1", Constitution: 50, Comprehension: 50,
                    Energy: 100, LastPracticeDay: 1, Technique: technique,
                    Techniques: [technique], AutoCultivation: true)
            ]);

        var next = new CultivationDailyPhase().Execute(initial,
            new WorldTickContext("cultivation-day-2", new WorldDay(2), 0));
        var profile = next.CultivationProfileItems.Single();

        Assert.Equal(53, profile.Experience);
        Assert.Equal(53, profile.RealmProgress);
        Assert.Equal(80, profile.Energy);
        Assert.Equal(53, profile.DailyExperience);
        Assert.Equal(2, profile.LastPracticeDay);
        Assert.Equal(1, profile.InsightCount);
        Assert.Equal(140, profile.Technique!.Proficiency);
        Assert.Equal(0, initial.CultivationProfileItems.Single().Technique!.Proficiency);
        Assert.Equal(initial.Society, next.Society);
    }

    [Fact]
    public void Breakthrough_success_advances_realm_and_consumes_resources_atomically()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [new Person("p1", "修士", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p1", Constitution: 50, Comprehension: 50,
                    Energy: 100, SpiritStones: 3, RealmProgress: 400,
                    RealmStage: 3, LastPracticeDay: 10)
            ]);
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.AttemptBreakthrough("breakthrough-success", 0,
            new WorldDay(10), "p1", roll: 0);

        Assert.True(result.Committed, result.RejectionReason);
        var profile = kernel.State.CultivationProfileItems.Single();
        Assert.Equal(CultivationRealm.QiRefining, profile.Realm);
        Assert.Equal(0, profile.RealmStage);
        Assert.Equal(0, profile.RealmProgress);
        Assert.Equal(60, profile.Energy);
        Assert.Equal(0, profile.SpiritStones);
        Assert.Single(kernel.EventLog);
    }

    [Fact]
    public void Breakthrough_failure_reduces_progress_but_does_not_change_realm()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [new Person("p1", "修士", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p1", Constitution: 50, Comprehension: 50,
                    Energy: 100, SpiritStones: 3, RealmProgress: 400,
                    RealmStage: 3, LastPracticeDay: 10)
            ]);
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.AttemptBreakthrough("breakthrough-failure", 0,
            new WorldDay(10), "p1", roll: 99);

        Assert.True(result.Committed, result.RejectionReason);
        var profile = kernel.State.CultivationProfileItems.Single();
        Assert.Equal(CultivationRealm.Mortal, profile.Realm);
        Assert.Equal(3, profile.RealmStage);
        Assert.Equal(360, profile.RealmProgress);
        Assert.Equal(60, profile.Energy);
        Assert.Equal(0, profile.SpiritStones);
    }

    [Fact]
    public void Manual_cultivation_profiles_are_not_changed_by_daily_world_tick()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(1,
                [new Person("p1", "修士", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("p1", Energy: 10, LastPracticeDay: 0,
                    AutoCultivation: false)
            ]);

        var next = new CultivationDailyPhase().Execute(initial,
            new WorldTickContext("manual-only", new WorldDay(2), 0));

        Assert.Equal(initial.CultivationProfileItems.Single(), next.CultivationProfileItems.Single());
    }

    [Fact]
    public void Cultivation_profile_requires_a_registered_person_and_valid_realm_stage()
    {
        var invalid = new IntegratedWorldState(
            new SocietyState(1, [], [], [new Region("river", "河谷")], [], []),
            CultivationProfiles:
            [
                new CultivationProfile("missing-person", RealmStage: 4)
            ]);

        var violations = invalid.ValidateInvariants();

        Assert.NotEmpty(violations);
    }
}
