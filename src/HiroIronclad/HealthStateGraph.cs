using MegaCrit.Sts2.Core.Animation;

namespace HiroIronclad;

// Pure state construction, shared by the native animator and the CLR probe.
// Conditions are mutually exclusive, including exact 25% and 10% boundaries.
internal sealed class HealthStateGraph
{
    internal readonly AnimState Normal = new("idle_loop", true);
    internal readonly AnimState Low = new("low_health_loop", true);
    internal readonly AnimState Critical = new("critical_health_loop", true);
    internal readonly AnimState Relaxed = new("relaxed_loop", true);
    internal readonly AnimState Dead = new("die");
    internal readonly AnimState IdleRouter = new("hiro_idle_router");
    internal readonly List<(AnimState State, Func<bool> Condition)> IdleBranches = [];
    internal readonly List<(AnimState State, string Trigger)> Actions;
    private readonly Func<double> _fraction;

    internal HealthStateGraph(Func<double> fraction, List<(AnimState, string)> actions)
    {
        _fraction = fraction;
        Actions = actions;
        foreach (var candidate in new[] {Normal, Low, Critical})
        {
            Func<bool> condition = () => SelectIdle(_fraction()) == candidate.Id;
            IdleBranches.Add((candidate, condition));
            IdleRouter.AddBranch("Idle", candidate, condition);
            foreach (var (action, _) in Actions) action.AddNextState(candidate, condition);
        }
    }

    internal static string SelectIdle(double fraction)
        => fraction <= .10 ? "critical_health_loop" : fraction <= .25 ? "low_health_loop" : "idle_loop";

    internal AnimState Initial => IdleRouter.CallTrigger("Idle")!;
    internal static bool IsIdle(string? name)
        => name is "idle_loop" or "low_health_loop" or "critical_health_loop";

    // HP events only update idle. Completion may repair a previously queued idle
    // chosen before a self-damage/heal effect changed HP during the action.
    internal bool ShouldRefresh(string? current, string? completed = null)
        => current != SelectIdle(_fraction()) &&
           (IsIdle(current) || (current == completed && Actions.Any(x => x.State.Id == completed)));
}
