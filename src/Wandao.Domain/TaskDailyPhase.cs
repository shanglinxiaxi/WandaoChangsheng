namespace Wandao.Domain;

/// <summary>
/// Deterministic task dependency and actor-dispatch phase.
/// It owns only task assignment records; domain effects are left to their owning phases.
/// </summary>
public sealed class TaskDailyPhase : IWorldSnapshotTickPhase<IntegratedWorldState>
{
    public string PhaseId => "tasks";
    public int Order => 7;
    public IReadOnlyList<string> DependsOn => ["cultivation"];

    public IntegratedWorldState Execute(IntegratedWorldState candidate, WorldTickContext context) =>
        Propose(candidate, context).Apply(candidate);

    public IWorldTickProposal<IntegratedWorldState> Propose(
        IntegratedWorldState snapshot, WorldTickContext context)
    {
        var tasks = snapshot.Society.Tasks.ToDictionary(task => task.Id, StringComparer.Ordinal);
        var completed = snapshot.Society.CompletedTaskIds.ToHashSet(StringComparer.Ordinal);
        ValidateGraph(tasks, completed);

        var assignments = snapshot.TaskAssignmentItems.ToList();
        var alreadyAssigned = assignments
            .Where(item => item.Status == TaskAssignmentStatus.Assigned &&
                item.AssignedDay == context.Day.Value)
            .Select(item => item.TaskId)
            .ToHashSet(StringComparer.Ordinal);
        var occupiedActors = assignments
            .Where(item => item.Status == TaskAssignmentStatus.Assigned &&
                item.AssignedDay == context.Day.Value)
            .SelectMany(item => item.ActorIds)
            .ToHashSet(StringComparer.Ordinal);

        foreach (var task in snapshot.Society.Tasks
            .OrderByDescending(item => item.Priority)
            .ThenBy(item => item.Id, StringComparer.Ordinal))
        {
            if (completed.Contains(task.Id) || alreadyAssigned.Contains(task.Id))
                continue;
            if ((task.DependsOn ?? []).Any(dependency => !completed.Contains(dependency)))
                continue;
            if (task.ActorIds.Count == 0 ||
                task.Action == SocietyAction.TrainSkill && task.ActorIds.Count < 2 ||
                task.Action == SocietyAction.TrainSkill && task.TrainingSkill is null)
                continue;

            var actors = task.ActorIds.Select(id => snapshot.Society.People.FirstOrDefault(person =>
                person.Id == id && person.Active && person.RegionId == task.RegionId && person.Energy > 0))
                .ToArray();
            if (actors.Any(person => person is null) ||
                task.ActorIds.Any(occupiedActors.Contains))
                continue;
            var resolvedActors = actors.Cast<Person>().ToArray();
            if (!RolesSatisfy(task.Action, resolvedActors))
                continue;

            assignments.Add(new SocietyTaskAssignment(
                task.Id, context.Day.Value, task.ActorIds.ToArray()));
            alreadyAssigned.Add(task.Id);
            foreach (var actorId in task.ActorIds) occupiedActors.Add(actorId);
        }

        var proposedAssignments = assignments.ToArray();
        return new WorldTickProposal<IntegratedWorldState>(current => current with
        {
            TaskAssignments = proposedAssignments
        });
    }

    public IReadOnlyList<WorldEvent> Events(WorldTickContext context) =>
    [
        new WorldEvent($"tick:{context.TickId}:tasks", context.Day,
            "task_dispatch_settled", "tasks", "任务依赖与人员可用性检查完成，生成确定性分派记录")
    ];

    private static bool RolesSatisfy(SocietyAction action, IReadOnlyList<Person> actors)
    {
        var requiredRole = action switch
        {
            SocietyAction.Harvest or SocietyAction.Store => SocietyRole.Farmer,
            SocietyAction.Transport => SocietyRole.Carrier,
            SocietyAction.Trade => SocietyRole.Merchant,
            SocietyAction.AssessTax or SocietyAction.Relief => SocietyRole.Official,
            _ => (SocietyRole?)null
        };
        return requiredRole is null || actors.Any(actor => actor.Role == requiredRole);
    }

    private static void ValidateGraph(
        IReadOnlyDictionary<string, SocietyTask> tasks,
        IReadOnlySet<string> completed)
    {
        var visiting = new HashSet<string>(StringComparer.Ordinal);
        var visited = new HashSet<string>(StringComparer.Ordinal);
        void Visit(string id)
        {
            if (completed.Contains(id) || visited.Contains(id)) return;
            if (!tasks.TryGetValue(id, out var task))
                throw new InvalidOperationException("任务依赖不存在且未完成：" + id);
            if (!visiting.Add(id))
                throw new InvalidOperationException("任务依赖存在循环：" + id);
            foreach (var dependency in task.DependsOn ?? [])
                Visit(dependency);
            visiting.Remove(id);
            visited.Add(id);
        }

        foreach (var id in tasks.Keys.OrderBy(value => value, StringComparer.Ordinal))
            Visit(id);
    }
}
