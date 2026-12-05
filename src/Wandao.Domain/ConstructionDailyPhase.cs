namespace Wandao.Domain;

public sealed record ConstructionBlueprint(
    BuildingType Type,
    int TreasuryCost,
    int MinimumLabor,
    int MinimumLandArea,
    IReadOnlyDictionary<string, int> MaterialCost,
    IReadOnlyDictionary<SocietySkill, int> MinimumSkills,
    IReadOnlyCollection<BuildingType> Prerequisites,
    int MinimumPopulation = 0,
    int MinimumOrder = 0);

public static class ConstructionBlueprints
{
    private static IReadOnlyDictionary<string, int> Materials(params (string Id, int Amount)[] items) =>
        items.ToDictionary(item => item.Id, item => item.Amount, StringComparer.Ordinal);

    private static IReadOnlyDictionary<SocietySkill, int> Skills(params (SocietySkill Skill, int Rank)[] items) =>
        items.ToDictionary(item => item.Skill, item => item.Rank);

    private static IReadOnlyCollection<BuildingType> Requires(params BuildingType[] items) =>
        new HashSet<BuildingType>(items);

    public static ConstructionBlueprint Get(BuildingType type) => type switch
    {
        BuildingType.Granary => new(type, 10, 3, 2,
            Materials(("timber", 20), ("stone", 10)),
            Skills((SocietySkill.Construction, 3)), Requires()),
        BuildingType.Workshop => new(type, 20, 4, 3,
            Materials(("timber", 30), ("stone", 15), ("iron", 5)),
            Skills((SocietySkill.Construction, 4), (SocietySkill.Craftsmanship, 2)),
            Requires(BuildingType.Granary)),
        BuildingType.Academy => new(type, 40, 5, 4,
            Materials(("timber", 40), ("stone", 30)),
            Skills((SocietySkill.Construction, 5), (SocietySkill.Governance, 2)),
            Requires(BuildingType.Workshop)),
        BuildingType.Infirmary => new(type, 35, 4, 3,
            Materials(("timber", 25), ("stone", 25), ("herbs", 10)),
            Skills((SocietySkill.Construction, 3), (SocietySkill.Medicine, 5), (SocietySkill.PublicHealth, 2)),
            Requires(BuildingType.Academy)),
        BuildingType.Wall => new(type, 45, 8, 5,
            Materials(("stone", 60), ("timber", 15), ("iron", 5)),
            Skills((SocietySkill.Construction, 8), (SocietySkill.Engineering, 3)),
            Requires(BuildingType.Workshop)),
        BuildingType.Fortress => new(type, 100, 15, 12,
            Materials(("stone", 100), ("timber", 40), ("iron", 20)),
            Skills((SocietySkill.Construction, 10), (SocietySkill.Fortification, 8), (SocietySkill.Engineering, 5)),
            Requires(BuildingType.Wall, BuildingType.Academy), 20, 40),
        BuildingType.Castle => new(type, 250, 30, 20,
            Materials(("stone", 180), ("timber", 100), ("iron", 50)),
            Skills((SocietySkill.Construction, 15), (SocietySkill.Fortification, 12),
                (SocietySkill.Engineering, 10), (SocietySkill.Governance, 8)),
            Requires(BuildingType.Fortress, BuildingType.Academy), 50, 60),
        BuildingType.City => new(type, 600, 60, 30,
            Materials(("stone", 300), ("timber", 200), ("iron", 100)),
            Skills((SocietySkill.Construction, 20), (SocietySkill.Fortification, 15),
                (SocietySkill.Engineering, 15), (SocietySkill.Governance, 15)),
            Requires(BuildingType.Fortress, BuildingType.Castle, BuildingType.Academy), 100, 70),
        _ => throw new ArgumentOutOfRangeException(nameof(type))
    };
}

/// <summary>
/// Advances active construction from one immutable world snapshot.
/// Only project progress/default status and construction-contract cash settlement are proposed.
/// </summary>
public sealed class ConstructionDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "construction";
    public int Order => 4;
    public IReadOnlyList<string> DependsOn => ["economy"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var day = context.Day.Value;
        var projects = new Dictionary<string, ConstructionProject>(StringComparer.Ordinal);
        var assignedWorkers = new HashSet<string>(StringComparer.Ordinal);
        var accounts = snapshot.EconomicAccountItems;
        var ledger = snapshot.EconomicLedgerItems;

        foreach (var project in snapshot.ProjectItems.OrderBy(item => item.Id, StringComparer.Ordinal))
        {
            var updated = project;
            if (project.Defaulted || project.Progress >= 100)
            {
                projects[project.Id] = updated;
                continue;
            }
            if (project.ContractDueDay > 0 && day > project.ContractDueDay)
            {
                updated = project with { Defaulted = true, DefaultedDay = day };
                projects[project.Id] = updated;
                continue;
            }

            var blueprint = ConstructionBlueprints.Get(project.Type);
            if (!project.Delegated && !project.MaterialsCommitted)
            {
                projects[project.Id] = updated;
                continue;
            }
            int availableLabor;
            int skillTotal = 0;
            Person[] workers = Array.Empty<Person>();
            Contractor? contractor = null;

            if (project.Delegated)
            {
                contractor = snapshot.ContractorItems.FirstOrDefault(item =>
                    item.Id == project.ContractorId && item.RegionId == project.RegionId && item.Active);
                if (contractor is null)
                {
                    projects[project.Id] = updated;
                    continue;
                }
                availableLabor = contractor.AvailableLabor;
                foreach (var requirement in blueprint.MinimumSkills)
                {
                    var actual = project.ContractorSkills?.GetValueOrDefault(requirement.Key) ?? 0;
                    if (actual < requirement.Value)
                    {
                        availableLabor = 0;
                        break;
                    }
                    skillTotal += actual;
                }
            }
            else
            {
                var workerIds = project.WorkerIds ?? [];
                workers = workerIds.Select(id => snapshot.Society.People.FirstOrDefault(person =>
                    person.Id == id && person.Active && person.RegionId == project.RegionId && person.Energy > 0))
                    .Where(person => person is not null)
                    .Cast<Person>()
                    .Where(person => !assignedWorkers.Contains(person.Id))
                    .ToArray();
                availableLabor = workers.Length;
                foreach (var requirement in blueprint.MinimumSkills)
                {
                    var actual = workers.Sum(worker => worker.SkillRank(requirement.Key));
                    if (actual < requirement.Value)
                    {
                        availableLabor = 0;
                        break;
                    }
                    skillTotal += actual;
                }
            }

            if (availableLabor < blueprint.MinimumLabor)
            {
                projects[project.Id] = updated;
                continue;
            }
            if (!project.Delegated)
                foreach (var worker in workers) assignedWorkers.Add(worker.Id);

            var laborFactor = Math.Clamp(availableLabor / blueprint.MinimumLabor, 1, 3);
            var progress = Math.Min(100, checked(project.Progress + (10 + skillTotal / 3) * laborFactor));
            updated = updated with { Progress = progress };

            if (project.Delegated && contractor?.AccountId is not null && project.ContractTotal > 0)
            {
                var region = snapshot.Society.Regions.FirstOrDefault(item => item.Id == project.RegionId);
                if (region?.TreasuryAccountId is not null)
                {
                    var targetPaid = progress >= 100 && project.QualityAccepted
                        ? project.ContractTotal
                        : progress >= 50
                            ? (project.ContractTotal * 70 + 99) / 100
                            : project.ContractPaid;
                    var amount = targetPaid - project.ContractPaid;
                    if (amount > 0)
                    {
                        var transfer = EconomicLedgerEngine.Transfer(
                            accounts, ledger, $"construction:{project.Id}:milestone:{targetPaid}",
                            day, region.TreasuryAccountId, contractor.AccountId, amount,
                            "construction_milestone", project.Id);
                        if (transfer.Success)
                        {
                            accounts = transfer.Accounts;
                            ledger = transfer.Entries;
                            updated = updated with { ContractPaid = targetPaid };
                        }
                    }
                }
            }
            projects[project.Id] = updated;
        }

        var projectUpdates = projects;
        var baselineAccounts = snapshot.EconomicAccountItems.ToDictionary(
            account => account.Id, account => account.Balance, StringComparer.Ordinal);
        var accountDeltas = accounts.ToDictionary(
            account => account.Id,
            account => checked(account.Balance - baselineAccounts[account.Id]),
            StringComparer.Ordinal);
        var newLedgerEntries = ledger.Skip(snapshot.EconomicLedgerItems.Count).ToArray();
        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            Projects = current.ProjectItems.Select(project =>
                projectUpdates.TryGetValue(project.Id, out var updated) ? updated : project).ToArray(),
            EconomicAccounts = current.EconomicAccountItems.Select(account =>
                accountDeltas.TryGetValue(account.Id, out var delta) && delta != 0
                    ? account with { Balance = checked(account.Balance + delta) }
                    : account).ToArray(),
            EconomicLedger = current.EconomicLedgerItems.Concat(newLedgerEntries).ToArray()
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:construction", context.Day,
            "construction_settled", "construction", "建设项目工期、施工进度与委托合同节点结算完成")
    ];
}
