using System.Reflection;
using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Combat;

namespace HiroIronclad;

[HarmonyPatch(typeof(CharacterModel), nameof(CharacterModel.GenerateAnimator))]
internal static class HealthVisualPatch
{
    private static readonly MethodInfo AnimationStatesGetter = AccessTools.PropertyGetter(typeof(CharacterModel), "AnimationStates")
        ?? throw new MissingMethodException("CharacterModel.AnimationStates");
    internal static readonly ConditionalWeakTable<CreatureAnimator, HealthVisualContext> Contexts = new();

    private static bool Prefix(CharacterModel __instance, MegaSprite controller, Creature creature, ref CreatureAnimator __result)
    {
        if (__instance is not Ironclad || controller.BoundObject is not Node2D sprite || !sprite.HasMeta("hiro_ironclad_skin")) return true;
        try
        {
            if (!controller.HasAnimation("critical_health_loop")) return true;
            // Invoke the real virtual getter so Ironclad's heavyAttack and any
            // extensions of AnimationStates retain their triggers and metadata.
            var actions = (List<(AnimState, string)>)AnimationStatesGetter.Invoke(__instance, null)!;
            if(PowerVisualSystem.TryBuild(controller,creature,actions,out var powerAnimator))
            {
                __result=powerAnimator!;
                return false;
            }
            var graph = new HealthStateGraph(creature.GetHpPercentRemaining, actions);
            var animator = new CreatureAnimator(graph.Initial, controller);
            foreach (var (state, condition) in graph.IdleBranches) animator.AddAnyState("Idle", state, condition);
            animator.AddAnyState("Relaxed", graph.Relaxed);
            animator.AddAnyState("Dead", graph.Dead);
            foreach (var (state, trigger) in graph.Actions) animator.AddAnyState(trigger, state);
            var context = new HealthVisualContext(creature, sprite, controller, animator, graph);
            Contexts.Add(animator, context);
            context.Subscribe();
            __result = animator;
            GD.Print("[HiroIronclad] Health animator bound: normal >25%, low <=25%, critical <=10%.");
            return false;
        }
        catch (Exception error)
        {
            GD.PushWarning("[HiroIronclad] Health animator fallback: " + error.Message);
            return true;
        }
    }
}

internal sealed class HealthVisualContext(Creature creature, Node2D sprite, MegaSprite controller, CreatureAnimator animator, HealthStateGraph graph)
{
    internal void Subscribe()
    {
        creature.CurrentHpChanged += OnHpChanged;
        creature.MaxHpChanged += OnHpChanged;
        sprite.TreeExiting += Unsubscribe;
    }

    private void Unsubscribe()
    {
        creature.CurrentHpChanged -= OnHpChanged;
        creature.MaxHpChanged -= OnHpChanged;
        sprite.TreeExiting -= Unsubscribe;
        HealthVisualPatch.Contexts.Remove(animator);
    }

    private void OnHpChanged(int _, int __) => Refresh(null);

    internal void OnCompleted(GodotObject track)
    {
        if (track.Call("get_track_index").AsInt32() != 0) return;
        // Signal arguments are borrowed: disposing this binding would dispose
        // the engine's track wrapper before its other listeners finish.
        var entry = new MegaTrackEntry(track);
        Refresh(entry.GetAnimationName());
        GC.KeepAlive(track);
    }

    private void Refresh(string? completed)
    {
        if (creature.IsDead || !GodotObject.IsInstanceValid(sprite) || sprite.IsQueuedForDeletion()) return;
        try
        {
            var liveState=controller.GetAnimationState();
            string? current = liveState.GetCurrentAnimationName();
            if (graph.ShouldRefresh(current, completed)) animator.SetTrigger("Idle");
        }
        catch (Exception error)
        {
            GD.PushWarning("[HiroIronclad] Health visual refresh skipped: " + error.Message);
        }
    }
}

[HarmonyPatch]
internal static class HealthAnimationCompletedPatch
{
    private static MethodBase TargetMethod() => AccessTools.Method(typeof(CreatureAnimator), "OnAnimationCompleted")
        ?? throw new MissingMethodException("CreatureAnimator.OnAnimationCompleted");

    private static void Postfix(CreatureAnimator __instance, [HarmonyArgument(2)] GodotObject track)
    {
        if(PowerVisualSystem.Animators.TryGetValue(__instance,out var powerContext))
        {
            try{powerContext.Completed(track);}catch(Exception error){GD.PushWarning("[HiroIronclad] Power completion refresh skipped: "+error.Message);}
            return;
        }
        if (!HealthVisualPatch.Contexts.TryGetValue(__instance, out var context)) return;
        try { context.OnCompleted(track); }
        catch (Exception error) { GD.PushWarning("[HiroIronclad] Health completion refresh skipped: " + error.Message); }
    }
}

[HarmonyPatch(typeof(NCreatureVisuals), nameof(NCreatureVisuals.IsPlayingIdleAnimation))]
internal static class CriticalIdleRecognitionPatch
{
    private static void Postfix(NCreatureVisuals __instance, ref bool __result)
    {
        if (__result || __instance.GetNodeOrNull<Node2D>("Visuals")?.HasMeta("hiro_ironclad_skin") != true) return;
        __result = PowerStateGraph.IsIdle(__instance.SpineAnimation.GetCurrentAnimationName());
    }
}
