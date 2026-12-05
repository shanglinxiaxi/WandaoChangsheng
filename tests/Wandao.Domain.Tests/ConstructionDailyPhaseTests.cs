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
