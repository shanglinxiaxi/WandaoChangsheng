using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class CultivationControlTests
{
    [Fact]
    public void SetAutoCultivation_ChangesOnlyTheSelectedProfileThroughAtomicKernelCommit()
    {
        var initial = Wandao.Infrastructure.WorldSeedFactory.CreateInitial();
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.SetAutoCultivation(
            "auto-cultivation-off", 0, new WorldDay(1), "person-founder-001", false);

        Assert.True(result.Committed, result.RejectionReason);
        var profile = Assert.Single(kernel.State.CultivationProfileItems);
        Assert.False(profile.AutoCultivation);
        Assert.Equal(initial.CultivationProfileItems.Single().RealmProgress, profile.RealmProgress);
        Assert.Equal(1, kernel.Revision);
        Assert.Single(kernel.EventLog);
        Assert.Equal("auto_cultivation_disabled", Assert.Single(kernel.EventLog).EventType);
    }

    [Fact]
    public void SetAutoCultivation_RejectsNoOpAndUnknownOrDeceasedPeople()
    {
        var initial = Wandao.Infrastructure.WorldSeedFactory.CreateInitial();
        var kernel = new IntegratedWorldKernel(initial);

        var noOp = kernel.SetAutoCultivation(
            "auto-cultivation-noop", 0, new WorldDay(1), "person-founder-001", true);
        Assert.False(noOp.Committed);
        Assert.Equal(0, kernel.Revision);

        var missing = kernel.SetAutoCultivation(
            "auto-cultivation-missing", 0, new WorldDay(1), "missing", false);
        Assert.False(missing.Committed);
        Assert.Equal(0, kernel.Revision);
        Assert.True(kernel.State.CultivationProfileItems.Single().AutoCultivation);
    }

    [Fact]
    public void SetAutoCultivation_RejectsAStaleWorldDay()
    {
        var initial = Wandao.Infrastructure.WorldSeedFactory.CreateInitial();
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.SetAutoCultivation(
            "auto-cultivation-stale", 0, new WorldDay(2), "person-founder-001", false);

        Assert.False(result.Committed);
        Assert.Equal(0, kernel.Revision);
        Assert.True(kernel.State.CultivationProfileItems.Single().AutoCultivation);
    }

    [Fact]
    public void DisablingAutoCultivation_PreventsTheNextDailyPracticeSettlement()
    {
        var initial = Wandao.Infrastructure.WorldSeedFactory.CreateInitial();
        var kernel = new IntegratedWorldKernel(initial);
        var disabled = kernel.SetAutoCultivation(
            "auto-cultivation-off", 0, new WorldDay(1), "person-founder-001", false);
        Assert.True(disabled.Committed);

        var tick = kernel.RunWorldTick("day-two", 1, new WorldDay(2));

        Assert.True(tick.Committed, tick.RejectionReason);
        var profile = kernel.State.CultivationProfileItems.Single();
        Assert.False(profile.AutoCultivation);
        Assert.Equal(0, profile.Experience);
        Assert.Equal(85, profile.Energy);
    }
}
