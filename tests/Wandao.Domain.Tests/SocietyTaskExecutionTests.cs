using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class SocietyTaskExecutionTests
{
    private static IntegratedWorldState MigrationState() => new(
        new SocietyState(11,
            [
                new Person("p1", "迁徙者甲", SocietyRole.Farmer, "river", "home"),
                new Person("p2", "迁徙者乙", SocietyRole.Farmer, "river", "home")
            ],
            [new Household("home", "river", Population: 4, Grain: 30,
                ChildCount: 1, AdultCount: 3)],
            [new Region("river", "河谷"), new Region("coast", "海滨")],
            [
                new SocietyTask("migrate-family", SocietyAction.Migrate, ["p1"],
                    "river", HouseholdId: "home", TargetRegionId: "coast",
                    RouteDanger: 20)
            ], []),
        Health: [new HealthRecord("home", DiseaseBurden: 20, Sanitation: 60, Nutrition: 70)]);

    private static IntegratedWorldState SplitState() => new(
        new SocietyState(11,
            [
                new Person("p1", "分家甲", SocietyRole.Farmer, "river", "home"),
                new Person("p2", "分家乙", SocietyRole.Farmer, "river", "home"),
                new Person("p3", "留家丙", SocietyRole.Farmer, "river", "home")
            ],
            [new Household("home", "river", Population: 10, Grain: 100,
                ChildCount: 2, AdultCount: 8)],
            [new Region("river", "河谷")],
            [
                new SocietyTask("split-family", SocietyAction.SplitHousehold, ["p1", "p2"],
                    "river", HouseholdId: "home", NewHouseholdId: "home-young")
            ], []),
        Land: [new LandParcel("field", "river", 2, 80, "home")],
        Health: [new HealthRecord("home", DiseaseBurden: 35, Sanitation: 70, Nutrition: 80)]);

    [Fact]
    public void Migration_moves_household_and_all_registered_members_and_records_route_exposure()
    {
        var initial = MigrationState() with
        {
            TaskAssignments =
            [
                new SocietyTaskAssignment("migrate-family", 11, ["p1"])
            ]
        };

        var result = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("migration-execution", new WorldDay(12), 0));

        var next = result.State;
        Assert.Equal("coast", next.Society.Households.Single().RegionId);
        Assert.All(next.Society.People, person => Assert.Equal("coast", person.RegionId));
        Assert.Equal(22, next.HealthItems.Single().DiseaseBurden);
        Assert.Contains("migrate-family", next.Society.CompletedTaskIds);
        Assert.Equal(TaskAssignmentStatus.Completed, next.TaskAssignmentItems.Single().Status);
        Assert.Contains(result.Events, item => item.EventType == "society_task_completed");
        Assert.Contains(next.EventItems, item => item.Type == "society_task_completed");
        Assert.Equal("river", initial.Society.Households.Single().RegionId);
    }

    [Fact]
    public void Household_split_conserves_people_grain_and_cohorts_and_keeps_land_with_parent()
    {
        var initial = SplitState() with
        {
            TaskAssignments =
            [
                new SocietyTaskAssignment("split-family", 11, ["p1", "p2"])
            ]
        };

        var result = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("family-split", new WorldDay(12), 0));
        var next = result.State;
        var parent = next.Society.Households.Single(home => home.Id == "home");
        var child = next.Society.Households.Single(home => home.Id == "home-young");

        Assert.Equal(8, parent.Population);
        Assert.Equal(2, child.Population);
        Assert.Equal(10, parent.Population + child.Population);
        Assert.Equal(100, parent.Grain + child.Grain);
        Assert.Equal(2, parent.ChildCount + child.ChildCount);
        Assert.Equal(8, parent.AdultCount + child.AdultCount);
        Assert.Equal(parent.Population, parent.ChildCount + parent.AdultCount + parent.ElderCount);
        Assert.Equal(child.Population, child.ChildCount + child.AdultCount + child.ElderCount);
        Assert.Equal("home-young", next.Society.People.Single(person => person.Id == "p1").HouseholdId);
        Assert.Equal("home-young", next.Society.People.Single(person => person.Id == "p2").HouseholdId);
        Assert.Equal("home", next.Society.People.Single(person => person.Id == "p3").HouseholdId);
        Assert.Equal("home", next.LandItems.Single().OwnerId);
        Assert.False(child.HasLandRight);
        Assert.Equal(2, next.HealthItems.Count);
        Assert.Contains("split-family", next.Society.CompletedTaskIds);
        Assert.Equal(10, initial.Society.Households.Single().Population);
    }

    [Fact]
    public void Migration_runs_inside_default_kernel_commit_and_publishes_task_event()
    {
        var initial = MigrationState() with
        {
            TaskAssignments =
            [
                new SocietyTaskAssignment("migrate-family", 11, ["p1"])
            ]
        };
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.RunWorldTick("migration-world-tick", 0, new WorldDay(12));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal("coast", kernel.State.Society.Households.Single().RegionId);
        Assert.All(kernel.State.Society.People, person => Assert.Equal("coast", person.RegionId));
        Assert.Contains(kernel.EventLog, item => item.EventType == "society_task_completed");
        Assert.Equal(1, kernel.Revision);
        Assert.Equal(12, kernel.State.Society.Day);
    }

    [Fact]
    public void Trade_task_moves_inventory_and_cash_through_double_entry_ledger()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(11,
                [new Person("merchant", "商人", SocietyRole.Merchant, "river")],
                [], [new Region("river", "河谷")],
                [
                    new SocietyTask("trade-task", SocietyAction.Trade, ["merchant"], "river",
                        Amount: 2, CommodityId: "灵米", BuyerAccountId: "buyer",
                        SellerAccountId: "seller", UnitPrice: 10)
                ], []),
            EconomicAccounts:
            [
                new EconomicAccount("buyer", "买方", EconomicAccountKind.Household, "CNY", 100),
                new EconomicAccount("seller", "卖方", EconomicAccountKind.Merchant, "CNY", 0)
            ],
            EconomicInventories: [new EconomicInventory("seller", "灵米", 5)],
            TaskAssignments:
            [
                new SocietyTaskAssignment("trade-task", 11, ["merchant"])
            ]);
        var result = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("trade-task-execution", new WorldDay(12), 0));
        var next = result.State;

        Assert.Equal(80, next.EconomicAccountItems.Single(item => item.Id == "buyer").Balance);
        Assert.Equal(20, next.EconomicAccountItems.Single(item => item.Id == "seller").Balance);
        Assert.Equal(3, next.EconomicInventoryItems.Single(item => item.AccountId == "seller").Quantity);
        Assert.Equal(2, next.EconomicInventoryItems.Single(item => item.AccountId == "buyer").Quantity);
        Assert.Equal(20, next.EconomicLedgerItems.Single().Amount);
        Assert.Contains("trade-task", next.Society.CompletedTaskIds);
    }

    [Fact]
    public void Multi_day_migration_reserves_travel_days_before_changing_region()
    {
        var initial = MigrationState() with
        {
            Society = MigrationState().Society with
            {
                Tasks =
                [
                    new SocietyTask("migrate-family", SocietyAction.Migrate, ["p1"],
                        "river", HouseholdId: "home", TargetRegionId: "coast", TravelDays: 2)
                ]
            },
            TaskAssignments =
            [
                new SocietyTaskAssignment("migrate-family", 11, ["p1"],
                    TaskAssignmentStatus.InProgress, RemainingTravelDays: 2)
            ]
        };

        var day12 = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("migration-travel-1", new WorldDay(12), 0)).State;
        Assert.Equal("river", day12.Society.Households.Single().RegionId);
        Assert.Equal(1, day12.TaskAssignmentItems.Single().RemainingTravelDays);
        Assert.Equal(TaskAssignmentStatus.InProgress, day12.TaskAssignmentItems.Single().Status);

        var day13 = new TaskDailyPhase().ExecuteWithEvents(day12,
            new WorldTickContext("migration-travel-2", new WorldDay(13), 0)).State;
        Assert.Equal("coast", day13.Society.Households.Single().RegionId);
        Assert.Equal(TaskAssignmentStatus.Completed, day13.TaskAssignmentItems.Single().Status);
    }
}
