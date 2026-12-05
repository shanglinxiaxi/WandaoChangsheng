using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class TaskDailyPhaseTests
{
    private static IntegratedWorldState State(IReadOnlyList<SocietyTask> tasks,
        IReadOnlyList<string>? completed = null) => new(
        new SocietyState(10,
            [
                new Person("farmer", "农户", SocietyRole.Farmer, "river"),
                new Person("merchant", "商人", SocietyRole.Merchant, "river"),
                new Person("official", "官吏", SocietyRole.Official, "river"),
                new Person("carrier", "脚夫", SocietyRole.Carrier, "river", Energy: 0)
            ],
            [new Household("home", "river", Population: 10)],
            [new Region("river", "河谷")],
            tasks,
            completed ?? []),
        EconomicAccounts:
        [
            new EconomicAccount("buyer", "买方", EconomicAccountKind.Household, "CNY", 100),
            new EconomicAccount("seller", "卖方", EconomicAccountKind.Merchant, "CNY", 0)
        ],
        EconomicInventories: [new EconomicInventory("seller", "grain", 5)]);

    [Fact]
    public void In_progress_assignment_status_preserves_existing_serialized_enum_values()
    {
        Assert.Equal(0, (int)TaskAssignmentStatus.Assigned);
        Assert.Equal(1, (int)TaskAssignmentStatus.Completed);
        Assert.Equal(2, (int)TaskAssignmentStatus.Deferred);
        Assert.Equal(3, (int)TaskAssignmentStatus.Failed);
        Assert.Equal(4, (int)TaskAssignmentStatus.InProgress);
    }

    [Fact]
    public void Task_dispatch_obeys_dependencies_roles_priority_and_actor_exclusivity()
    {
        var initial = State([
            new SocietyTask("rest-farmer", SocietyAction.Rest, ["farmer"], "river", Priority: 10),
            new SocietyTask("harvest-farmer", SocietyAction.Harvest, ["farmer"], "river",
                HouseholdId: "home", Priority: 5),
            new SocietyTask("trade-merchant", SocietyAction.Trade, ["merchant"], "river",
                DependsOn: ["rest-farmer"], Priority: 20, CommodityId: "grain",
                BuyerAccountId: "buyer", SellerAccountId: "seller", UnitPrice: 1),
            new SocietyTask("trade-wrong-role", SocietyAction.Trade, ["farmer"], "river",
                Priority: 1),
            new SocietyTask("transport-exhausted", SocietyAction.Transport, ["carrier"], "river",
                TargetRegionId: "river", RouteCost: 1, Priority: 1)
        ]);

        var next = new TaskDailyPhase().Execute(initial,
            new WorldTickContext("task-day-11", new WorldDay(11), 0));

        Assert.Equal(["rest-farmer"], next.TaskAssignmentItems.Select(x => x.TaskId).ToArray());
        Assert.Empty(initial.TaskAssignmentItems);
        Assert.Equal(initial.Society.Tasks, next.Society.Tasks);
        Assert.All(initial.Society.People.Where(person => person.Id != "carrier"),
            person => Assert.Equal(10, person.Energy));
        Assert.Equal(0, initial.Society.People.Single(person => person.Id == "carrier").Energy);
        Assert.Equal(11, next.Society.People.Single(person => person.Id == "farmer").Energy);
        Assert.Equal(0, next.Society.People.Single(person => person.Id == "carrier").Energy);
    }

    [Fact]
    public void Completed_dependency_unlocks_child_task_on_following_dispatch()
    {
        var initial = State([
            new SocietyTask("rest-farmer", SocietyAction.Rest, ["farmer"], "river"),
            new SocietyTask("trade-merchant", SocietyAction.Trade, ["merchant"], "river",
                DependsOn: ["rest-farmer"], CommodityId: "grain",
                BuyerAccountId: "buyer", SellerAccountId: "seller", UnitPrice: 1)
        ], ["rest-farmer"]);

        var next = new TaskDailyPhase().Execute(initial,
            new WorldTickContext("task-unlocked", new WorldDay(11), 0));

        Assert.Equal(["trade-merchant"], next.TaskAssignmentItems.Select(x => x.TaskId).ToArray());
    }

    [Fact]
    public void Dispatch_replaces_dead_or_unhealthy_requested_worker_with_best_available_qualified_worker()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10,
                [
                    new Person("dead-farmer", "离岗农户", SocietyRole.Farmer, "river", "home", Active: false),
                    new Person("healthy-farmer", "健康农户", SocietyRole.Farmer, "river", "home", Energy: 90)
                ],
                [new Household("home", "river", Population: 2, Grain: 20)],
                [new Region("river", "河谷", FieldGrain: 5)],
                [new SocietyTask("harvest", SocietyAction.Harvest, ["dead-farmer"], "river",
                    HouseholdId: "home")], []),
            PersonProfiles:
            [
                new PersonLifeProfile("dead-farmer", PersonSex.Male, 1, DeathDay: 5, DeathCause: "病故"),
                new PersonLifeProfile("healthy-farmer", PersonSex.Male, 1, Health: 95)
            ]);

        var next = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("adaptive-dispatch", new WorldDay(11), 0)).State;

        Assert.Equal(["healthy-farmer"], next.TaskAssignmentItems.Single().ActorIds);
        Assert.Equal(["healthy-farmer"], next.Society.Tasks.Single().ActorIds);
        Assert.Equal(TaskAssignmentStatus.Assigned, next.TaskAssignmentItems.Single().Status);
    }

    [Fact]
    public void Dispatch_prefers_the_worker_with_the_strongest_required_skill()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10,
                [
                    new Person("novice", "新手农户", SocietyRole.Farmer, "river", "home",
                        Energy: 80, Skills: new Dictionary<SocietySkill, int>
                        {
                            [SocietySkill.Agriculture] = 1
                        }),
                    new Person("expert", "熟练农户", SocietyRole.Farmer, "river", "home",
                        Energy: 70, Skills: new Dictionary<SocietySkill, int>
                        {
                            [SocietySkill.Agriculture] = 9
                        })
                ],
                [new Household("home", "river", Population: 2, Grain: 20)],
                [new Region("river", "河谷", FieldGrain: 5)],
                [new SocietyTask("harvest", SocietyAction.Harvest, ["novice"], "river",
                    HouseholdId: "home")], []),
            PersonProfiles:
            [
                new PersonLifeProfile("novice", PersonSex.Male, 1, Health: 90),
                new PersonLifeProfile("expert", PersonSex.Male, 1, Health: 90)
            ]);

        var next = new TaskDailyPhase().Execute(initial,
            new WorldTickContext("skill-ranked-dispatch", new WorldDay(11), 0));

        Assert.Equal(["expert"], next.TaskAssignmentItems.Single().ActorIds);
        Assert.Equal(["expert"], next.Society.Tasks.Single().ActorIds);
    }

    [Fact]
    public void Deferred_assignment_is_reassigned_after_original_worker_becomes_unavailable()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10,
                [
                    new Person("old-worker", "旧农户", SocietyRole.Farmer, "river", "home", Active: false),
                    new Person("replacement", "替补农户", SocietyRole.Farmer, "river", "home", Energy: 70)
                ],
                [new Household("home", "river", Population: 2, Grain: 20)],
                [new Region("river", "河谷", FieldGrain: 5)],
                [new SocietyTask("harvest", SocietyAction.Harvest, ["old-worker"], "river",
                    HouseholdId: "home")], []),
            PersonProfiles:
            [
                new PersonLifeProfile("old-worker", PersonSex.Male, 1, DeathDay: 5, DeathCause: "病故"),
                new PersonLifeProfile("replacement", PersonSex.Male, 1, Health: 90)
            ],
            TaskAssignments:
            [
                new SocietyTaskAssignment("harvest", 9, ["old-worker"], TaskAssignmentStatus.Deferred)
            ]);

        var result = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("retry-reassign", new WorldDay(11), 0));
        var next = result.State;

        Assert.Equal(["replacement"], next.TaskAssignmentItems.Single().ActorIds);
        Assert.Equal(["replacement"], next.Society.Tasks.Single().ActorIds);
        Assert.Equal(11, next.TaskAssignmentItems.Single().AssignedDay);
        Assert.Contains(result.Events, item => item.EventType == "society_task_reassigned");
        Assert.DoesNotContain(initial.TaskAssignmentItems, item => item.ActorIds.Contains("replacement"));
    }

    [Fact]
    public void Task_dependency_cycle_is_rejected_before_any_assignment_is_proposed()
    {
        var initial = State([
            new SocietyTask("task-a", SocietyAction.Rest, ["farmer"], "river",
                DependsOn: ["task-b"]),
            new SocietyTask("task-b", SocietyAction.Rest, ["merchant"], "river",
                DependsOn: ["task-a"])
        ]);

        Assert.Throws<InvalidOperationException>(() =>
            new TaskDailyPhase().ExecuteWithEvents(initial,
                new WorldTickContext("cyclic-tasks", new WorldDay(11), 0)));
        Assert.Empty(initial.TaskAssignmentItems);
    }

    [Fact]
    public void Task_assignments_are_local_proposals_and_do_not_complete_or_execute_tasks()
    {
        var initial = State([
            new SocietyTask("rest-farmer", SocietyAction.Rest, ["farmer"], "river")
        ]);

        var execution = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("local-task-execution", new WorldDay(11), 0));
        var next = execution.State;

        Assert.Single(next.TaskAssignmentItems);
        Assert.Empty(next.Society.CompletedTaskIds);
        Assert.Single(next.Society.Tasks);
        Assert.Equal(11, next.Society.People.Single(x => x.Id == "farmer").Energy);
    }
}
