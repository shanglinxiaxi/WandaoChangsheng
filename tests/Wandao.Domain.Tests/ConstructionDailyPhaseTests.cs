using Wandao.Domain;
using Xunit;

namespace Wandao.Domain.Tests;

public sealed class ConstructionDailyPhaseTests
{
    private static IntegratedWorldState State(
        int day = 10,
        int progress = 0,
        bool delegated = false,
        int dueDay = 0,
        int contractPaid = 0,
        bool qualityAccepted = false) => new(
        new SocietyState(day,
            [
                new Person("worker-1", "营造甲", SocietyRole.Official, "river",
                    Energy: 10, Skills: new Dictionary<SocietySkill, int>
                    {
                        [SocietySkill.Construction] = 1
                    }),
                new Person("worker-2", "营造乙", SocietyRole.Official, "river",
                    Energy: 10, Skills: new Dictionary<SocietySkill, int>
                    {
                        [SocietySkill.Construction] = 1
                    }),
                new Person("worker-3", "营造丙", SocietyRole.Official, "river",
                    Energy: 10, Skills: new Dictionary<SocietySkill, int>
                    {
                        [SocietySkill.Construction] = 1
                    })
            ],
            [], [new Region("river", "河谷", TreasuryAccountId: "treasury",
                FiscalExpenseAccountId: "expense")], [], []),
        Land: [new LandParcel("site", "river", 2, 80, "owner",
            Use: LandUse.ConstructionSite, ReservedByProjectId: "project-1")],
        Projects:
        [
            new ConstructionProject("project-1", "river", BuildingType.Granary,
                Progress: progress, Delegated: delegated, MaterialsCommitted: true,
                LandParcelId: "site", ContractorId: delegated ? "contractor" : null,
                ContractorSkills: delegated
                    ? new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 3 }
                    : null,
                WorkerIds: delegated ? [] : ["worker-1", "worker-2", "worker-3"],
                ContractTotal: delegated ? 20 : 0, ContractPaid: contractPaid,
                ContractDueDay: dueDay, QualityAccepted: qualityAccepted)
        ],
        Contractors: delegated
            ? [new Contractor("contractor", "river", "营造承包队",
                new Dictionary<string, int> { ["Construction"] = 3 },
                AvailableLabor: 6, AccountId: "contractor-cash")]
            : [],
        EconomicAccounts:
        [
            new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
            new EconomicAccount("expense", "public", EconomicAccountKind.Business, "CNY", 0),
            new EconomicAccount("contractor-cash", "contractor", EconomicAccountKind.Business, "CNY", 0)
        ]);

    private static IntegratedWorldState StartState(bool delegated = false) => new(
        new SocietyState(10,
            [
                new Person("worker-1", "营造甲", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 1 }),
                new Person("worker-2", "营造乙", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 1 }),
                new Person("worker-3", "营造丙", SocietyRole.Official, "river",
                    Skills: new Dictionary<SocietySkill, int> { [SocietySkill.Construction] = 1 })
            ],
            [new Household("home", "river", Population: 20)],
            [new Region("river", "河谷", TreasuryAccountId: "treasury",
                FiscalExpenseAccountId: "expense")], [], []),
        Land: [new LandParcel("site", "river", 2, 80, "home")],
        Stocks: [new ResourceStock("river", new Dictionary<string, int>
        {
            ["timber"] = 20, ["stone"] = 10
        })],
        Contractors: delegated
            ? [new Contractor("contractor", "river", "承包队",
                new Dictionary<string, int> { ["Construction"] = 3 }, 3,
                AccountId: "contractor-cash")]
            : [],
        EconomicAccounts:
        [
            new EconomicAccount("treasury", "river", EconomicAccountKind.Government, "CNY", 100),
            new EconomicAccount("expense", "public", EconomicAccountKind.Business, "CNY", 0),
            new EconomicAccount("contractor-cash", "contractor", EconomicAccountKind.Business, "CNY", 0)
        ]);

    [Fact]
    public void Starting_self_build_reserves_land_and_commits_materials_and_fiscal_cost()
    {
        var kernel = new IntegratedWorldKernel(StartState());

        var result = kernel.StartConstruction("start-granary", 0, new WorldDay(10),
            "granary-1", "home", "river", BuildingType.Granary, "site",
            ["worker-1", "worker-2", "worker-3"]);

        Assert.True(result.Committed, result.RejectionReason);
        Assert.True(kernel.State.ProjectItems.Single().MaterialsCommitted);
        Assert.Equal("granary-1", kernel.State.LandItems.Single().ReservedByProjectId);
        Assert.Equal(LandUse.ConstructionSite, kernel.State.LandItems.Single().Use);
        var stock = kernel.State.StockItems.Single().Items;
        Assert.Equal(0, stock["timber"]);
        Assert.Equal(0, stock["stone"]);
        Assert.Equal(90, kernel.State.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(10, kernel.State.EconomicAccountItems.Single(x => x.Id == "expense").Balance);
        Assert.Single(kernel.State.EconomicLedgerItems);
        Assert.Single(kernel.EventLog);
    }

    [Fact]
    public void Starting_delegated_build_pays_only_thirty_percent_deposit_and_keeps_materials_uncommitted()
    {
        var kernel = new IntegratedWorldKernel(StartState(delegated: true));

        var result = kernel.StartConstruction("start-delegated", 0, new WorldDay(10),
            "delegated-granary", "home", "river", BuildingType.Granary, "site",
            [], delegated: true, contractorId: "contractor", authorized: true,
            contractDueDay: 40);

        Assert.True(result.Committed, result.RejectionReason);
        var project = kernel.State.ProjectItems.Single();
        Assert.True(project.Delegated);
        Assert.False(project.MaterialsCommitted);
        Assert.Equal(20, project.ContractTotal);
        Assert.Equal(6, project.ContractPaid);
        Assert.Equal(94, kernel.State.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(6, kernel.State.EconomicAccountItems.Single(x => x.Id == "contractor-cash").Balance);
        Assert.Equal(20, kernel.State.StockItems.Single().Items["timber"]);
    }

    [Fact]
    public void Starting_build_without_prerequisite_rejects_without_reserving_land_or_spending_resources()
    {
        var kernel = new IntegratedWorldKernel(StartState());

        var result = kernel.StartConstruction("start-workshop", 0, new WorldDay(10),
            "workshop-1", "home", "river", BuildingType.Workshop, "site",
            ["worker-1", "worker-2", "worker-3"]);

        Assert.False(result.Committed);
        Assert.Empty(kernel.State.ProjectItems);
        Assert.Null(kernel.State.LandItems.Single().ReservedByProjectId);
        Assert.Equal(100, kernel.State.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Empty(kernel.State.EconomicLedgerItems);
        Assert.Equal(0, kernel.Revision);
    }

    [Fact]
    public void Self_build_advances_only_with_required_labor_and_aggregate_skills()
    {
        var initial = State();
        var next = new ConstructionDailyPhase().Execute(initial,
            new WorldTickContext("build-day-11", new WorldDay(11), 0));

        Assert.Equal(11, next.ProjectItems.Single().Progress);
        Assert.Equal(0, initial.ProjectItems.Single().Progress);
        Assert.Equal(0, next.EconomicLedgerItems.Count);
    }

    [Fact]
    public void Delegated_build_pays_seventy_percent_contract_milestone_after_half_progress()
    {
        var initial = State(progress: 40, delegated: true, dueDay: 30, contractPaid: 6);
        var next = new ConstructionDailyPhase().Execute(initial,
            new WorldTickContext("contract-day-11", new WorldDay(11), 0));

        var project = next.ProjectItems.Single();
        Assert.Equal(62, project.Progress);
        Assert.Equal(14, project.ContractPaid);
        Assert.Equal(92, next.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(8, next.EconomicAccountItems.Single(x => x.Id == "contractor-cash").Balance);
        Assert.Equal("construction_milestone", Assert.Single(next.EconomicLedgerItems).EntryType);
        Assert.Equal(100, initial.EconomicAccountItems.Sum(x => x.Balance));
        Assert.Equal(100, next.EconomicAccountItems.Sum(x => x.Balance));
    }

    [Fact]
    public void Project_past_contract_deadline_defaults_without_fabricating_penalty()
    {
        var initial = State(day: 21, progress: 40, delegated: true, dueDay: 20, contractPaid: 6);
        var next = new ConstructionDailyPhase().Execute(initial,
            new WorldTickContext("contract-default", new WorldDay(22), 0));
        var project = next.ProjectItems.Single();

        Assert.True(project.Defaulted);
        Assert.Equal(22, project.DefaultedDay);
        Assert.Equal(40, project.Progress);
        Assert.Equal(0, project.PenaltyAmount);
        Assert.Empty(next.EconomicLedgerItems);
    }

    [Fact]
    public void Commissioning_requires_inspection_and_pays_final_contract_milestone_atomically()
    {
        var initial = State(progress: 100, delegated: true, dueDay: 30, contractPaid: 14) with
        {
            Society = State(progress: 100, delegated: true, dueDay: 30, contractPaid: 14).Society with
            {
                People =
                [
                    new Person("inspector", "验收官", SocietyRole.Official, "river",
                        Skills: new Dictionary<SocietySkill, int>
                        {
                            [SocietySkill.Engineering] = 3,
                            [SocietySkill.Governance] = 2
                        })
                ]
            }
        };
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.CommissionConstruction("commission-1", 0, new WorldDay(10),
            "project-1", ["inspector"]);

        Assert.True(result.Committed, result.RejectionReason);
        Assert.Equal(BuildingType.Granary, kernel.State.BuildingItems.Single().Type);
        Assert.Equal(100, kernel.State.BuildingItems.Single().Condition);
        Assert.True(kernel.State.ProjectItems.Single().QualityAccepted);
        Assert.Equal(20, kernel.State.ProjectItems.Single().ContractPaid);
        Assert.Equal(94, kernel.State.EconomicAccountItems.Single(x => x.Id == "treasury").Balance);
        Assert.Equal(6, kernel.State.EconomicAccountItems.Single(x => x.Id == "contractor-cash").Balance);
        Assert.Equal("construction_final_payment", Assert.Single(kernel.State.EconomicLedgerItems).EntryType);
        Assert.Single(kernel.EventLog);
        Assert.Single(kernel.State.EventItems);
    }

    [Fact]
    public void Commissioning_with_unqualified_inspectors_is_rejected_without_partial_building()
    {
        var initial = State(progress: 100);
        var kernel = new IntegratedWorldKernel(initial);

        var result = kernel.CommissionConstruction("commission-rejected", 0, new WorldDay(10),
            "project-1", ["worker-1"]);

        Assert.False(result.Committed);
        Assert.Empty(kernel.State.BuildingItems);
        Assert.False(kernel.State.ProjectItems.Single().QualityAccepted);
        Assert.Equal(0, kernel.Revision);
        Assert.Empty(kernel.EventLog);
    }

    [Fact]
    public void Construction_blueprints_preserve_prerequisite_and_material_requirements()
    {
        var castle = ConstructionBlueprints.Get(BuildingType.Castle);
        Assert.Equal(30, castle.MinimumLabor);
        Assert.Equal(20, castle.MinimumLandArea);
        Assert.Contains(BuildingType.Fortress, castle.Prerequisites);
        Assert.Contains(BuildingType.Academy, castle.Prerequisites);
        Assert.Equal(180, castle.MaterialCost["stone"]);
        Assert.Equal(250, castle.TreasuryCost);
    }
}
