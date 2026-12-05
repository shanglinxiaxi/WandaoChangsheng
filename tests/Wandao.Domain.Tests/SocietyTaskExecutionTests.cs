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
                ChildCount: 2, AdultCount: 8, EconomicAccountId: "home-cash")],
            [new Region("river", "河谷")],
            [
                new SocietyTask("split-family", SocietyAction.SplitHousehold, ["p1", "p2"],
                    "river", HouseholdId: "home", NewHouseholdId: "home-young")
            ], []),
        Land: [new LandParcel("field", "river", 2, 80, "home")],
        Health: [new HealthRecord("home", DiseaseBurden: 35, Sanitation: 70, Nutrition: 80)],
        EconomicAccounts:
        [
            new EconomicAccount("home-cash", "home", EconomicAccountKind.Household, "CNY", 100)
        ]);

    [Fact]
    public void Migration_moves_household_and_all_registered_members_and_records_route_exposure()
    {
        var initial = MigrationState() with
        {
            TaskAssignments =
            [
                new SocietyTaskAssignment("migrate-family", 7199, ["p1"])
            ]
        };

        var result = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("migration-execution", new WorldDay(12), 0));

        var next = result.State;
        Assert.True(next.TaskAssignmentItems.Single().Status == TaskAssignmentStatus.Completed,
            next.TaskAssignmentItems.Single().Note);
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
        Assert.Equal(80, next.EconomicAccountItems.Single(item => item.Id == "home-cash").Balance);
        Assert.Equal(20, next.EconomicAccountItems.Single(item => item.Id == "home-young:cash").Balance);
        Assert.Equal(100, next.EconomicAccountItems.Sum(item => item.Balance));
        Assert.Equal("home-young:cash", child.EconomicAccountId);
        Assert.Contains("split-family", next.Society.CompletedTaskIds);
        Assert.Equal(10, initial.Society.Households.Single().Population);
    }

    [Fact]
    public void Construction_workers_are_reserved_and_pending_society_tasks_are_deferred()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(11,
                [new Person("worker", "营造者", SocietyRole.Official, "river")],
                [], [new Region("river", "河谷")],
                [new SocietyTask("rest", SocietyAction.Rest, ["worker"], "river")], []),
            Projects:
            [
                new ConstructionProject("project", "river", BuildingType.Workshop,
                    Progress: 50, MaterialsCommitted: true, WorkerIds: ["worker"])
            ],
            TaskAssignments: [new SocietyTaskAssignment("rest", 11, ["worker"]) ]);

        var next = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("worker-exclusive", new WorldDay(12), 0)).State;

        Assert.Equal(TaskAssignmentStatus.Deferred, next.TaskAssignmentItems.Single().Status);
        Assert.Empty(next.Society.CompletedTaskIds);
        Assert.Equal(11, next.Society.People.Single().Energy);
        Assert.Empty(next.ValidateInvariants());
    }

    [Fact]
    public void Inheritance_transfers_existing_debt_only_when_heir_credit_can_cover_it()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("parent", "长者", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "parent-cash"),
                    new Person("child", "继承人", SocietyRole.Farmer, "river", "home",
                        EconomicAccountId: "child-cash")
                ],
                [new Household("home", "river", Population: 2, Grain: 20)],
                [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("parent-cash", "parent", EconomicAccountKind.Household,
                    "CNY", -40, CreditLimit: 100),
                new EconomicAccount("child-cash", "child", EconomicAccountKind.Household,
                    "CNY", 20, CreditLimit: 50)
            ],
            PersonProfiles:
            [
                new PersonLifeProfile("parent", PersonSex.Male, 1, Health: 0),
                new PersonLifeProfile("child", PersonSex.Male, 1, FatherId: "parent")
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("inherit-debt", new WorldDay(7200), 0));

        Assert.Equal(0, next.EconomicAccountItems.Single(item => item.Id == "parent-cash").Balance);
        Assert.Equal(-20, next.EconomicAccountItems.Single(item => item.Id == "child-cash").Balance);
        var inheritance = Assert.Single(next.InheritanceRecordItems);
        Assert.Equal(40, inheritance.Amount);
        Assert.True(inheritance.LiabilityTransferred);
        Assert.Equal(-20, next.EconomicAccountItems.Sum(item => item.Balance));
    }

    [Fact]
    public void Inheritance_moves_commodity_inventory_between_personal_accounts_without_loss()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(7199,
                [
                    new Person("parent", "长者", SocietyRole.Merchant, "river", "home",
                        EconomicAccountId: "parent-cash"),
                    new Person("child", "继承人", SocietyRole.Merchant, "river", "home",
                        EconomicAccountId: "child-cash")
                ],
                [new Household("home", "river", Population: 2, Grain: 20)],
                [new Region("river", "河谷")], [], []),
            EconomicAccounts:
            [
                new EconomicAccount("parent-cash", "parent", EconomicAccountKind.Household, "CNY", 0),
                new EconomicAccount("child-cash", "child", EconomicAccountKind.Household, "CNY", 0)
            ],
            EconomicInventories: [new EconomicInventory("parent-cash", "灵石", 10)],
            PersonProfiles:
            [
                new PersonLifeProfile("parent", PersonSex.Male, 1, Health: 0),
                new PersonLifeProfile("child", PersonSex.Male, 1, FatherId: "parent")
            ]);

        var next = new SocietyDynamicsDailyPhase().Execute(initial,
            new WorldTickContext("inherit-inventory", new WorldDay(7200), 0));

        Assert.DoesNotContain(next.EconomicInventoryItems,
            item => item.AccountId == "parent-cash" && item.CommodityId == "灵石");
        Assert.Equal(10, next.EconomicInventoryItems.Single(item =>
            item.AccountId == "child-cash" && item.CommodityId == "灵石").Quantity);
        var record = Assert.Single(next.InheritedInventoryItems);
        Assert.Equal("灵石", record.CommodityId);
        Assert.Equal(10, record.Quantity);
        Assert.Equal(0, Assert.Single(next.InheritanceRecordItems).Amount);
    }

    [Fact]
    public void Household_split_allocates_existing_debt_without_minting_or_erasing_liabilities()
    {
        var initial = SplitState() with
        {
            EconomicAccounts =
            [
                new EconomicAccount("home-cash", "home", EconomicAccountKind.Household,
                    "CNY", -100, CreditLimit: 200)
            ],
            TaskAssignments =
            [
                new SocietyTaskAssignment("split-family", 11, ["p1", "p2"])
            ]
        };

        var next = new TaskDailyPhase().ExecuteWithEvents(initial,
            new WorldTickContext("split-debt", new WorldDay(12), 0)).State;
        var parent = next.EconomicAccountItems.Single(item => item.Id == "home-cash");
        var child = next.EconomicAccountItems.Single(item => item.Id == "home-young:cash");

        Assert.Equal(-80, parent.Balance);
        Assert.Equal(-20, child.Balance);
        Assert.Equal(40, child.CreditLimit);
        Assert.Equal(160, parent.CreditLimit);
        Assert.Equal(200, parent.CreditLimit + child.CreditLimit);
        Assert.Equal(-100, next.EconomicAccountItems.Sum(item => item.Balance));
        Assert.Single(next.EconomicLedgerItems);
        Assert.Equal("household_split_liability", next.EconomicLedgerItems.Single().EntryType);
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
        Assert.Single(kernel.State.MigrationRecordItems);
        Assert.Contains(kernel.EventLog, item => item.EventType == "society_task_completed");
        Assert.Equal(1, kernel.Revision);
        Assert.Equal(12, kernel.State.Society.Day);
    }

    [Fact]
    public void Household_split_is_committed_with_population_health_land_and_cash_in_one_world_tick()
    {
        var initial = SplitState() with
        {
            TaskAssignments =
            [
                new SocietyTaskAssignment("split-family", 11, ["p1", "p2"])
            ]
        };
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.RunWorldTick("household-split-world-tick", 0, new WorldDay(12));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(2, kernel.State.Society.Households.Count);
        Assert.Equal(10, kernel.State.Society.Households.Sum(home => home.Population));
        Assert.Equal(90, kernel.State.Society.Households.Sum(home => home.Grain));
        Assert.Equal(100, kernel.State.EconomicAccountItems.Sum(account => account.Balance));
        Assert.Equal(2, kernel.State.HealthItems.Count);
        Assert.Equal("home-young", kernel.State.Society.People.Single(person =>
            person.Id == "p1").HouseholdId);
        Assert.Contains(kernel.EventLog, item => item.EventType == "society_task_completed");
        Assert.Equal(1, kernel.Revision);
        Assert.Equal(12, kernel.State.Society.Day);
    }

    [Fact]
    public void Completed_migration_drives_next_day_housing_land_market_wage_and_order_feedback()
    {
        var initial = MigrationState() with
        {
            Society = MigrationState().Society with
            {
                Day = 7199,
                Regions =
                [
                    new Region("river", "河谷"),
                    new Region("coast", "海滨")
                ],
                Tasks =
                [
                    new SocietyTask("migrate-family", SocietyAction.Migrate, ["p1"],
                        "river", HouseholdId: "home", TargetRegionId: "coast", RouteDanger: 10)
                ]
            },
            TaskAssignments = [new SocietyTaskAssignment("migrate-family", 7199, ["p1"])]
        };
        var kernel = new IntegratedWorldKernel(initial);

        var migration = kernel.RunWorldTick("migration-settlement", 0, new WorldDay(7200));
        Assert.True(migration.Committed, migration.RejectionReason);
        Assert.Equal("coast", kernel.State.Society.Households.Single().RegionId);
        Assert.Equal(4, Assert.Single(kernel.State.MigrationRecordItems).Population);

        var feedback = kernel.RunWorldTick("migration-feedback-next-day", 1, new WorldDay(7201));
        Assert.True(feedback.Committed, feedback.RejectionReason);
        var coast = kernel.State.Society.Regions.Single(region => region.Id == "coast");
        Assert.Equal(4, coast.MigrationInflow);
        Assert.True(coast.HousingDemand > 0);
        Assert.True(coast.HousingPrice > 100);
        Assert.True(coast.LandPriceIndex > 100);
        Assert.True(coast.LandDemand > 0);
        Assert.True(coast.WageIndex < 100);
        Assert.True(coast.Order < 60);
        Assert.True(coast.DemandBonus > 0);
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
    public void Harvest_store_and_transport_tasks_change_only_their_owned_grain_balances()
    {
        var state = new IntegratedWorldState(
            new SocietyState(11,
                [
                    new Person("farmer", "农户", SocietyRole.Farmer, "river", "home"),
                    new Person("farmer-2", "农户乙", SocietyRole.Farmer, "river", "home"),
                    new Person("carrier", "脚夫", SocietyRole.Carrier, "river")
                ],
                [new Household("home", "river", Population: 5, Grain: 20)],
                [
                    new Region("river", "河谷", Warehouse: 10, Capacity: 100, FieldGrain: 3),
                    new Region("coast", "海滨", Warehouse: 0, Capacity: 100)
                ],
                [
                    new SocietyTask("harvest", SocietyAction.Harvest, ["farmer"], "river",
                        HouseholdId: "home", Amount: 3),
                    new SocietyTask("store", SocietyAction.Store, ["farmer-2"], "river",
                        HouseholdId: "home", Amount: 5),
                    new SocietyTask("transport", SocietyAction.Transport, ["carrier"], "river",
                        TargetRegionId: "coast", Amount: 4)
                ], []),
            TaskAssignments:
            [
                new SocietyTaskAssignment("harvest", 11, ["farmer"]),
                new SocietyTaskAssignment("store", 11, ["farmer-2"]),
                new SocietyTaskAssignment("transport", 11, ["carrier"])
            ]);

        var result = new TaskDailyPhase().ExecuteWithEvents(state,
            new WorldTickContext("grain-actions", new WorldDay(12), 0));
        var next = result.State;

        Assert.Equal(18, next.Society.Households.Single().Grain);
        Assert.Equal(11, next.Society.Regions.Single(region => region.Id == "river").Warehouse);
        Assert.Equal(0, next.Society.Regions.Single(region => region.Id == "river").FieldGrain);
        Assert.Equal(4, next.Society.Regions.Single(region => region.Id == "coast").Warehouse);
        Assert.Equal(3, next.Society.CompletedTaskIds.Count);
        Assert.Equal(3, result.Events.Count(item => item.EventType == "society_task_completed"));
    }

    [Fact]
    public void Tax_and_relief_tasks_use_double_entry_accounts()
    {
        var state = new IntegratedWorldState(
            new SocietyState(11,
                [
                    new Person("official", "官吏", SocietyRole.Official, "river"),
                    new Person("official-2", "官吏乙", SocietyRole.Official, "river")
                ],
                [new Household("home", "river", EconomicAccountId: "home-cash")],
                [new Region("river", "河谷", TreasuryAccountId: "treasury",
                    FiscalExpenseAccountId: "expense")],
                [
                    new SocietyTask("tax", SocietyAction.AssessTax, ["official"], "river",
                        HouseholdId: "home", Amount: 10),
                    new SocietyTask("relief", SocietyAction.Relief, ["official-2"], "river",
                        HouseholdId: "home", Amount: 4)
                ], []),
            EconomicAccounts:
            [
                new EconomicAccount("home-cash", "home", EconomicAccountKind.Household, "CNY", 100),
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 50),
                new EconomicAccount("expense", "public", EconomicAccountKind.Business, "CNY", 0)
            ],
            TaskAssignments:
            [
                new SocietyTaskAssignment("tax", 11, ["official"]),
                new SocietyTaskAssignment("relief", 11, ["official-2"])
            ]);

        var next = new TaskDailyPhase().ExecuteWithEvents(state,
            new WorldTickContext("fiscal-tasks", new WorldDay(12), 0)).State;

        Assert.Equal(94, next.EconomicAccountItems.Single(item => item.Id == "home-cash").Balance);
        Assert.Equal(56, next.EconomicAccountItems.Single(item => item.Id == "treasury").Balance);
        Assert.Equal(2, next.EconomicLedgerItems.Count);
        Assert.Equal(150, next.EconomicAccountItems.Sum(item => item.Balance));
    }

    [Fact]
    public void Land_transfer_and_skill_training_tasks_commit_their_domain_effects()
    {
        var state = new IntegratedWorldState(
            new SocietyState(11,
                [
                    new Person("teacher", "师者", SocietyRole.Official, "river", "home",
                        Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Commerce] = 3 }),
                    new Person("student", "学徒", SocietyRole.Official, "river", "home"),
                    new Person("land-official", "地政官", SocietyRole.Official, "river")
                ],
                [
                    new Household("home", "river", Population: 5),
                    new Household("recipient", "river", Population: 2)
                ],
                [new Region("river", "河谷")],
                [
                    new SocietyTask("land-transfer", SocietyAction.TransferLand, ["land-official"],
                        "river", HouseholdId: "home", ParcelId: "field", TargetOwnerId: "recipient"),
                    new SocietyTask("train-commerce", SocietyAction.TrainSkill, ["teacher", "student"],
                        "river", TrainingSkill: SocietySkill.Commerce, Amount: 2)
                ], []),
            Land: [new LandParcel("field", "river", 2, 80, "home")],
            TaskAssignments:
            [
                new SocietyTaskAssignment("land-transfer", 11, ["land-official"]),
                new SocietyTaskAssignment("train-commerce", 11, ["teacher", "student"])
            ]);

        var next = new TaskDailyPhase().ExecuteWithEvents(state,
            new WorldTickContext("land-training", new WorldDay(12), 0)).State;

        Assert.Equal("recipient", next.LandItems.Single().OwnerId);
        Assert.Equal(2, next.Society.People.Single(person => person.Id == "student")
            .SkillRank(SocietySkill.Commerce));
        Assert.Equal(2, next.Society.People.Single(person => person.Id == "student").Experience);
        Assert.Equal(2, next.Society.CompletedTaskIds.Count);
    }

    [Fact]
    public void Exhausted_person_can_receive_rest_task_and_recover_energy()
    {
        var state = new IntegratedWorldState(
            new SocietyState(11,
                [new Person("worker", "劳作者", SocietyRole.Farmer, "river", Energy: 0, Workload: 5)],
                [], [new Region("river", "河谷")],
                [new SocietyTask("rest", SocietyAction.Rest, ["worker"], "river", Amount: 2)], []),
            TaskAssignments: [new SocietyTaskAssignment("rest", 11, ["worker"])]);

        var next = new TaskDailyPhase().ExecuteWithEvents(state,
            new WorldTickContext("rest-task", new WorldDay(12), 0)).State;
        var worker = next.Society.People.Single();

        Assert.Equal(20, worker.Energy);
        Assert.Equal(3, worker.Workload);
        Assert.Contains("rest", next.Society.CompletedTaskIds);
    }

    [Fact]
    public void Exhausted_worker_can_rest_then_retry_a_deferred_task_without_losing_assignment()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(11,
                [new Person("worker", "劳作者", SocietyRole.Farmer, "river", "home", Energy: 0)],
                [new Household("home", "river", Population: 2, Grain: 10)],
                [new Region("river", "河谷", FieldGrain: 1)],
                [
                    new SocietyTask("harvest", SocietyAction.Harvest, ["worker"], "river",
                        HouseholdId: "home"),
                    new SocietyTask("rest", SocietyAction.Rest, ["worker"], "river")
                ], []),
            TaskAssignments: [new SocietyTaskAssignment("harvest", 11, ["worker"])]);
        var phase = new TaskDailyPhase();

        var day12 = phase.ExecuteWithEvents(initial,
            new WorldTickContext("exhausted-day-12", new WorldDay(12), 0)).State;
        Assert.Equal(TaskAssignmentStatus.Deferred,
            day12.TaskAssignmentItems.Single(item => item.TaskId == "harvest").Status);
        Assert.Equal(TaskAssignmentStatus.Assigned,
            day12.TaskAssignmentItems.Single(item => item.TaskId == "rest").Status);

        var day13 = phase.ExecuteWithEvents(day12,
            new WorldTickContext("exhausted-day-13", new WorldDay(13), 0)).State;
        Assert.Equal(TaskAssignmentStatus.Completed,
            day13.TaskAssignmentItems.Single(item => item.TaskId == "rest").Status);
        Assert.Equal(TaskAssignmentStatus.Deferred,
            day13.TaskAssignmentItems.Single(item => item.TaskId == "harvest").Status);

        var day14 = phase.ExecuteWithEvents(day13,
            new WorldTickContext("exhausted-day-14", new WorldDay(14), 0)).State;
        Assert.Equal(TaskAssignmentStatus.Completed,
            day14.TaskAssignmentItems.Single(item => item.TaskId == "harvest").Status);
        Assert.Contains("harvest", day14.Society.CompletedTaskIds);
        Assert.Equal(11, day14.Society.Households.Single().Grain);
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
