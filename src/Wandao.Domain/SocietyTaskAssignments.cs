namespace Wandao.Domain;

public enum TaskAssignmentStatus { Assigned, InProgress, Completed, Deferred, Failed }

public sealed record SocietyTaskAssignment(
    string TaskId,
    int AssignedDay,
    IReadOnlyList<string> ActorIds,
    TaskAssignmentStatus Status = TaskAssignmentStatus.Assigned,
    string? Note = null,
    int RemainingTravelDays = 0,
    int AttemptCount = 0);
