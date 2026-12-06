using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class IntegratedWorldKernelTests
{
    private static IntegratedWorldState MakeState() => new(
        new SocietyState(
            90,
            [new Person("p1", "工匠", SocietyRole.Official, "river")],
            [
                new Household("family-a", "river", Population: 10, AdultCount: 8, ChildCount: 2),
                new Household("family-b", "river", Population: 5, AdultCount: 4, ChildCount: 1)
            ],
            [new Region("river", "河谷")],
            [],
            []),
        Land: [new LandParcel("field", "river", 2, 80, "family-a")]);

    private sealed class TickPhase(string id, int order, bool fail = false)
        : IWorldSnapshotTickPhase<IntegratedWorldState>
    {
        public string PhaseId => id;
        public int Order => order;
        public IReadOnlyList<string> DependsOn => order == 0 ? [] : [IntegratedWorldKernel.RequiredTickPhaseIds[order - 1]];

        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            Propose(candidate, context).Apply(candidate);

        public IWorldTickProposal<IntegratedWorldState> Propose(
            IntegratedWorldState snapshot, WorldTickContext context)
        {
            if (fail) throw new InvalidOperationException("阶段模拟失败");
            return new WorldTickProposal<IntegratedWorldState>(current => current);
        }

        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent($"tick:{context.TickId}:{id}", context.Day, "phase_completed", id, id)
        ];
    }

    private sealed class SequentialSocietyTestPhase(bool fail = false)
        : IWorldSequentialTickPhase<IntegratedWorldState>
    {
        public string PhaseId => "society";
        public int Order => 7;
        public IReadOnlyList<string> DependsOn => ["cultivation"];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            ExecuteWithEvents(candidate, context).State;
        public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
            IntegratedWorldState candidate, WorldTickContext context)
        {
            if (fail) throw new InvalidOperationException("阶段模拟失败");
            return (candidate, []);
        }
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent($"tick:{context.TickId}:society", context.Day, "phase_completed", "society", "society")
        ];
    }

    private sealed class SequentialTaskTestPhase(bool fail = false)
        : IWorldSequentialTickPhase<IntegratedWorldState>
    {
        public string PhaseId => "tasks";
        public int Order => 8;
        public IReadOnlyList<string> DependsOn => ["society"];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            ExecuteWithEvents(candidate, context).State;
        public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
            IntegratedWorldState candidate, WorldTickContext context)
        {
            if (fail) throw new InvalidOperationException("阶段模拟失败");
            return (candidate, []);
        }
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent($"tick:{context.TickId}:tasks", context.Day, "phase_completed", "tasks", "tasks")
        ];
    }

    private sealed class SequentialTravelTestPhase(bool fail = false)
        : IWorldSequentialTickPhase<IntegratedWorldState>
    {
        public string PhaseId => "travel";
        public int Order => 9;
        public IReadOnlyList<string> DependsOn => ["tasks"];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            ExecuteWithEvents(candidate, context).State;
        public (IntegratedWorldState State, IReadOnlyList<WorldEvent> Events) ExecuteWithEvents(
            IntegratedWorldState candidate, WorldTickContext context)
        {
            if (fail) throw new InvalidOperationException("旅行阶段模拟失败");
            return (candidate, []);
        }
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
        [
            new WorldEvent($"tick:{context.TickId}:travel", context.Day, "phase_completed", "travel", "travel")
        ];
    }

    private static IReadOnlyList<IWorldTickPhase<IntegratedWorldState>> AllPhases(string? failing = null) =>
        IntegratedWorldKernel.RequiredTickPhaseIds
            .Select((id, index) => (IWorldTickPhase<IntegratedWorldState>)(id switch
            {
                "society" => new SequentialSocietyTestPhase(id == failing),
                "tasks" => new SequentialTaskTestPhase(id == failing),
                "travel" => new SequentialTravelTestPhase(id == failing),
                _ => new TickPhase(id, index, id == failing)
            }))
            .ToArray();

    private sealed class SnapshotPatchPhase(
        string id, int order, IReadOnlyList<string> dependencies,
        Func<IntegratedWorldState, IWorldTickProposal<IntegratedWorldState>> proposal)
        : IWorldSnapshotTickPhase<IntegratedWorldState>
    {
        public string PhaseId => id;
        public int Order => order;
        public IReadOnlyList<string> DependsOn => dependencies;
        public IWorldTickProposal<IntegratedWorldState> Propose(
            IntegratedWorldState snapshot, WorldTickContext context)
        {
            return proposal(snapshot);
        }
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
            Propose(candidate, context).Apply(candidate);
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) => [];
    }

    [Fact]
    public void Snapshot_phases_read_the_same_baseline_and_merge_only_their_local_changes()
    {
        var initial = MakeState();
        var phases = AllPhases().ToArray();
        phases[0] = new SnapshotPatchPhase("environment", 0, [],
            snapshot => new WorldTickProposal<IntegratedWorldState>(current => current with
            {
                Society = current.Society with { Version = 50 }
            }));
        phases[1] = new SnapshotPatchPhase("population", 1, ["environment"],
            snapshot =>
            {
                var snapshotGrain = snapshot.Society.Households[0].Grain;
                return new WorldTickProposal<IntegratedWorldState>(current => current with
                {
                    Society = current.Society with
                    {
                        Regions = [current.Society.Regions[0] with { Order = snapshotGrain }]
                    }
                });
            });

        var kernel = new IntegratedWorldKernel(initial, phases);
        var result = kernel.RunWorldTick("snapshot-baseline", 0, new WorldDay(91));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(51, kernel.State.Society.Version);
        Assert.Equal(20, kernel.State.Society.Regions.Single().Order);
        Assert.Equal(10, kernel.State.Society.Households[0].Population);
    }

    [Fact]
    public void Default_kernel_registers_all_real_snapshot_only_phases_and_runs_one_atomic_day()
    {
        var kernel = new IntegratedWorldKernel(MakeState());

        Assert.Equal(IntegratedWorldKernel.RequiredTickPhaseIds.ToArray(),
            kernel.TickPhases.Select(phase => phase.PhaseId).ToArray());
        Assert.All(kernel.TickPhases.Take(7),
            phase => Assert.IsAssignableFrom<IWorldSnapshotTickPhase<IntegratedWorldState>>(phase));
        Assert.All(kernel.TickPhases.Skip(7),
            phase => Assert.IsAssignableFrom<IWorldSequentialTickPhase<IntegratedWorldState>>(phase));

        var result = kernel.RunWorldTick("default-pipeline-day-91", 0, new WorldDay(91));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(91, kernel.State.Society.Day);
        Assert.Equal(1, kernel.Revision);
        Assert.Equal(12, kernel.EventLog.Count);
        Assert.NotNull(kernel.State.Environment);
        Assert.Equal(91, kernel.State.Environment!.Day);
    }

    [Fact]
    public void Economy_and_construction_phase_ledger_deltas_merge_without_lost_transfers()
    {
        var initial = new IntegratedWorldState(
            new SocietyState(10, [], [], [
                new Region("river", "河谷", TreasuryAccountId: "treasury",
                    FiscalExpenseAccountId: "expense")
            ], [], []),
            Projects:
            [
                new ConstructionProject("project-1", "river", BuildingType.Granary,
                    Progress: 40, Delegated: true,
                    ContractorSkills: new Dictionary<SocietySkill, int>
                    {
                        [SocietySkill.Construction] = 3
                    },
                    ContractorId: "contractor", ContractTotal: 20,
                    ContractPaid: 6, ContractDueDay: 30)
            ],
            Contractors:
            [
                new Contractor("contractor", "river", "承包队",
                    new Dictionary<string, int> { ["Construction"] = 3 },
                    AvailableLabor: 6, AccountId: "contractor-cash")
            ],
            EconomicAccounts:
            [
                new EconomicAccount("buyer", "home", EconomicAccountKind.Household, "CNY", 100),
                new EconomicAccount("seller", "shop", EconomicAccountKind.Merchant, "CNY", 0),
                new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
                new EconomicAccount("expense", "public", EconomicAccountKind.Business, "CNY", 0),
                new EconomicAccount("contractor-cash", "contractor", EconomicAccountKind.Business, "CNY", 0)
            ],
            EconomicInventories: [new EconomicInventory("seller", "灵米", 5)],
            MarketOrders:
            [
                new MarketOrder("buy", "river", "灵米", MarketOrderSide.Buy, "buyer", 5, 5, 12, 10),
                new MarketOrder("sell", "river", "灵米", MarketOrderSide.Sell, "seller", 5, 5, 10, 10)
            ]);
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.RunWorldTick("cross-domain-ledger", 0, new WorldDay(11));

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(50, kernel.State.EconomicAccountItems.Single(x => x.Id == "buyer").Balance);
        Assert.Equal(50, kernel.State.EconomicAccountItems.Single(x => x.Id == "seller").Balance);
        Assert.Equal(92, kernel.State.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(8, kernel.State.EconomicAccountItems.Single(x => x.Id == "contractor-cash").Balance);
        Assert.Equal(2, kernel.State.EconomicLedgerItems.Count);
        Assert.Contains(kernel.State.EconomicLedgerItems, entry => entry.EntryType == "market_trade");
        Assert.Contains(kernel.State.EconomicLedgerItems, entry => entry.EntryType == "construction_milestone");
        Assert.Equal(200, kernel.State.EconomicAccountItems.Sum(account => account.Balance));
        Assert.Equal(200, initial.EconomicAccountItems.Sum(account => account.Balance));
    }

    [Fact]
    public void Integrated_command_commits_only_through_kernel_and_is_idempotent()
    {
        var kernel = new IntegratedWorldKernel(MakeState());
        var intents = new[]
        {
            new DomainWorldIntent("transfer-field", DomainWorldIntentType.TransferLand, "river",
                RequesterId: "family-a", ParcelId: "field", TargetOwnerId: "family-b")
        };

        var committed = kernel.CommitIntents("land-transfer-1", 0, new WorldDay(90), intents);
        var replay = kernel.CommitIntents("land-transfer-1", 1, new WorldDay(90), intents);

        Assert.True(committed.Committed);
        Assert.Equal("family-b", kernel.State.LandItems.Single().OwnerId);
        Assert.Equal(1, kernel.Revision);
        Assert.False(replay.Committed);
        Assert.Equal("duplicate_transaction", replay.RejectionReason);
        Assert.Single(kernel.EventLog);
    }

    private sealed class LegacyMutablePhase : IWorldTickPhase<IntegratedWorldState>
    {
        public string PhaseId => "environment";
        public int Order => 0;
        public IReadOnlyList<string> DependsOn => [];
        public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) => candidate;
        public IReadOnlyList<WorldEvent> Events(WorldTickContext context) => [];
    }

    [Fact]
    public void Integrated_tick_rejects_mutable_candidate_phase_contracts()
    {
        var phases = AllPhases().ToArray();
        phases[0] = new LegacyMutablePhase();
        var kernel = new IntegratedWorldKernel(MakeState(), phases);

        var result = kernel.RunWorldTick("legacy-phase", 0, new WorldDay(91));

        Assert.False(result.Committed);
        Assert.Contains("world_tick_phase_contract_invalid:environment", result.RejectionReason);
        Assert.Equal(90, kernel.State.Society.Day);
        Assert.Equal(0, kernel.Revision);
    }

    [Fact]
    public void Integrated_tick_requires_all_domain_phases_before_advancing_day()
    {
        var kernel = new IntegratedWorldKernel(MakeState(), AllPhases().Where(x => x.PhaseId != "economy"));

        var result = kernel.RunWorldTick("tick-91", 0, new WorldDay(91));

        Assert.False(result.Committed);
        Assert.Contains("world_tick_phase_registration_invalid:missing=economy", result.RejectionReason);
        Assert.Equal(90, kernel.State.Society.Day);
        Assert.Equal(0, kernel.Revision);
    }

    [Fact]
    public void Integrated_tick_commits_all_phases_and_calendar_as_one_revision()
    {
        var kernel = new IntegratedWorldKernel(MakeState(), AllPhases());

        var result = kernel.RunWorldTick("tick-91", 0, new WorldDay(91));

        Assert.True(result.Committed);
        Assert.Equal(91, kernel.State.Society.Day);
        Assert.Equal(2, kernel.State.Society.Version);
        Assert.Equal(1, kernel.Revision);
        Assert.Equal(11, kernel.EventLog.Select(x => x.EventId).Distinct(StringComparer.Ordinal).Count());
        Assert.Contains(kernel.State.EventItems, x => x.Type == "world_day_advanced");
    }

    [Fact]
    public void Integrated_tick_failure_does_not_advance_calendar_or_publish_events()
    {
        var kernel = new IntegratedWorldKernel(MakeState(), AllPhases("economy"));

        var result = kernel.RunWorldTick("tick-failed", 0, new WorldDay(91));

        Assert.False(result.Committed);
        Assert.Equal(90, kernel.State.Society.Day);
        Assert.Equal(1, kernel.State.Society.Version);
        Assert.Equal(0, kernel.Revision);
        Assert.Empty(kernel.EventLog);
        Assert.Empty(kernel.State.EventItems);
    }

    [Fact]
    public void Integrated_snapshot_deep_clone_does_not_share_nested_skill_maps()
    {
        var initial = MakeState() with
        {
            Society = MakeState().Society with
            {
                People = [new Person("p1", "工匠", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 2 })]
            }
        };

        var clone = initial.DeepClone();

        Assert.NotSame(initial.Society.People, clone.Society.People);
        Assert.NotSame(initial.Society.People[0].Skills, clone.Society.People[0].Skills);
        Assert.Equal(2, clone.Society.People[0].SkillRank(SocietySkill.Construction));
    }
}
