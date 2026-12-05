namespace Wandao.Domain;

public enum TaskAssignmentStatus { Assigned, Completed, Deferred, Failed, InProgress }

public sealed record SocietyTaskAssignment(
    string TaskId,
    int AssignedDay,
    IReadOnlyList<string> ActorIds,
    TaskAssignmentStatus Status = TaskAssignmentStatus.Assigned,
    string? Note = null,
    int RemainingTravelDays = 0,
    int AttemptCount = 0);
