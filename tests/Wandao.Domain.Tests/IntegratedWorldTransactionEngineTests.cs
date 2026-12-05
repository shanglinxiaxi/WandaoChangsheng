using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class IntegratedWorldTransactionEngineTests
{
    private static IntegratedWorldState MakeState() => new(
        new SocietyState(
            90,
            [
                new Person("p1", "工匠", SocietyRole.Official, "river", Skills:
                    new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 3 }),
                new Person("p2", "农夫", SocietyRole.Farmer, "river")
            ],
            [
                new Household("family-a", "river", Population: 10, AdultCount: 8, ChildCount: 2),
                new Household("family-b", "river", Population: 5, AdultCount: 4, ChildCount: 1)
            ],
            [new Region("river", "河谷")],
            [],
            []),
        Land: [
            new LandParcel("field", "river", 2, 80, "family-a"),
            new LandParcel("plot", "river", 3, 70, "player", LandUse.Wilderness)
        ]);

    [Fact]
    public void Transfer_land_changes_registered_owner_and_syncs_household_land()
    {
        var engine = new WorldTransactionEngine();
        var result = engine.Execute(MakeState(), "transfer-1", [
            new DomainWorldIntent("intent-1", DomainWorldIntentType.TransferLand, "river",
                RequesterId: "family-a", ParcelId: "field", TargetOwnerId: "family-b")
        ], advanceDay: false);

        Assert.Equal("family-b", result.State.LandItems.Single(x => x.Id == "field").OwnerId);
        Assert.Equal(0, result.State.Society.Households.Single(x => x.Id == "family-a").Farmland);
        Assert.Equal(2, result.State.Society.Households.Single(x => x.Id == "family-b").Farmland);
        Assert.Single(result.State.EventItems);
    }

    [Fact]
    public void Low_quality_land_cannot_become_farmland()
    {
        var initial = MakeState() with
        {
            Land = [new LandParcel("bad", "river", 2, 10, "player", LandUse.Wilderness)]
        };
        var engine = new WorldTransactionEngine();

        Assert.Throws<InvalidOperationException>(() => engine.Execute(initial, "land-use-1", [
            new DomainWorldIntent("intent-1", DomainWorldIntentType.ChangeLandUse, "river",
                RequesterId: "player", ParcelId: "bad", LandUse: LandUse.Farmland)
        ], advanceDay: false));
        Assert.Equal(LandUse.Wilderness, initial.LandItems.Single().Use);
    }

    [Fact]
    public void Skill_allocation_is_validated_and_persisted_in_new_snapshot()
    {
        var engine = new WorldTransactionEngine();
        var result = engine.Execute(MakeState(), "skills-1", [
            new DomainWorldIntent("intent-1", DomainWorldIntentType.AllocatePersonSkills, "river",
                ActorIds: ["p1"], PersonId: "p1",
                SkillAllocation: new Dictionary<SocietySkill, int>
                {
                    [SocietySkill.Construction] = 4,
                    [SocietySkill.Engineering] = 1
                })
        ], advanceDay: false);

        Assert.Equal(4, result.State.Society.People.Single(x => x.Id == "p1").SkillRank(SocietySkill.Construction));
        Assert.Equal(3, MakeState().Society.People.Single(x => x.Id == "p1").SkillRank(SocietySkill.Construction));
    }

    [Fact]
    public void Invalid_second_intent_rolls_back_first_intent_and_event_log()
    {
        var initial = MakeState();
        var engine = new WorldTransactionEngine();

        Assert.Throws<InvalidOperationException>(() => engine.Execute(initial, "atomic-1", [
            new DomainWorldIntent("first", DomainWorldIntentType.TransferLand, "river",
                RequesterId: "family-a", ParcelId: "field", TargetOwnerId: "family-b"),
            new DomainWorldIntent("second", DomainWorldIntentType.ChangeLandUse, "river",
                RequesterId: "player", ParcelId: "field", LandUse: LandUse.Farmland)
        ], advanceDay: false));

        Assert.Equal("family-a", initial.LandItems.Single(x => x.Id == "field").OwnerId);
        Assert.Empty(initial.EventItems);
    }

    [Fact]
    public void Daily_tick_is_rejected_until_daily_simulation_is_ported()
    {
        Assert.Throws<NotSupportedException>(() => new WorldTransactionEngine().Execute(
            MakeState(), "tick-1", [], advanceDay: true));
    }
}
