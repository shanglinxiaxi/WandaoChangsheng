using System.Security.Cryptography;
using System.Text.Json;
using Wandao.Domain;
using Wandao.Infrastructure;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class LongRunDeterminismTests
{
    [Fact]
    public void Three_hundred_sixty_five_day_world_runs_are_deterministic_and_preserve_invariants()
    {
        var first = RunYear();
        var second = RunYear();

        Assert.Equal(
            Convert.ToHexString(SHA256.HashData(JsonSerializer.SerializeToUtf8Bytes(first))),
            Convert.ToHexString(SHA256.HashData(JsonSerializer.SerializeToUtf8Bytes(second))));
        Assert.Equal(365, first.Society.Day);
        Assert.Empty(first.ValidateInvariants());
        Assert.Equal(first.Society.People.Select(person => person.Id).OrderBy(id => id),
            second.Society.People.Select(person => person.Id).OrderBy(id => id));
        Assert.Equal(first.Society.Households.Sum(home => home.Population),
            first.Society.People.Count(person => person.Active));
    }

    private static IntegratedWorldState RunYear()
    {
        var kernel = new IntegratedWorldKernel(WorldSeedFactory.CreateInitial());
        for (var day = 2; day <= 365; day++)
        {
            var result = kernel.RunWorldTick(
                $"long-run-year:{day}",
                kernel.Revision,
                new WorldDay(day));
            Assert.True(result.Committed, $"第 {day} 日结算失败：{result.RejectionReason}");
            Assert.Equal(day, kernel.State.Society.Day);
            Assert.Empty(kernel.State.ValidateInvariants());
        }

        return kernel.ReadSnapshot().State;
    }
}
