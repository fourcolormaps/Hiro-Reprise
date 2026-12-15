using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Saves;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Settings;
using System.Runtime.CompilerServices;

namespace HiroIronclad;

internal static class SignatureMoves
{
    internal static readonly string[] Phases = ["strike","pommel","anger","headbutt","bash","break","unrelenting","thunder",
        "challenge","challenge_rise","thrash","thrash_fall","tear","tear_up","tear_down",
        "conflagration","conflagration_press","conflagration_lift","pair","pair_return","slam","fiend","fiend_return"];
    internal static readonly string[] Clips =
        (from m in new[]{"hiro_", "hiro_strength_", "hiro_witch_"} from n in Phases select m+n).ToArray();
    internal static string? Resolve(CardModel source) => source switch
    {
        Bash => "bash", PommelStrike => "pommel", StrikeIronclad => "strike", Thunderclap => "thunder",
        TwinStrike when Duet.Settings.EnablePairStrike => "pair",
        BodySlam when Duet.Settings.EnableBodySlam => "slam",
        FiendFire when Duet.Settings.EnableFiendFire => "fiend",
        FightMe => "challenge", TearAsunder => "tear", Conflagration => "conflagration", Break => "break",
        Thrash => "thrash", Unrelenting => "unrelenting", Headbutt => "headbutt", Anger => "anger", _ => null
    };
    internal static string Phase(string name, int beat) => beat <= 0 ? name : name switch
    {
        "challenge" => beat%2!=0 ? "challenge_rise" : "challenge",
        "pair" => (beat&1)==1 ? "pair_return" : "pair",
        "fiend" => (beat&1)==1 ? "fiend_return" : "fiend",
        "thrash" => beat%2!=0 ? "thrash_fall" : "thrash",
        "tear" => beat%2!=0 ? "tear_up" : "tear_down",
        "conflagration" => beat%2!=0 ? "conflagration_press" : "conflagration_lift", _ => name
    };
    internal static float Rate => SaveManager.Instance.PrefsSave.FastMode switch
        { FastModeType.Fast => 2f, FastModeType.Instant => 2.5f, _ => 1f };
    internal static string Clip(string phase, HiroVisualState mode) =>
        (mode is HiroVisualState.WitchForm or HiroVisualState.WitchTransformation ? "hiro_witch_" :
         mode == HiroVisualState.Strengthened ? "hiro_strength_" : "hiro_")+phase;
}

// The native builder invokes the attacker factory immediately before its trigger, and
// the target factory once for each living target just before damage. Never wrap an
// async action or change hit count, delays, SFX or game RNG.
[HarmonyPatch(typeof(AttackCommand), nameof(AttackCommand.Execute))]
internal static class SignatureCommand
{
    private sealed class Attached { }
    private static readonly ConditionalWeakTable<AttackCommand, Attached> Wired = new();
    private static void Prefix(AttackCommand __instance, bool ____shouldPlayAnimation,
        string? ____attackerAnimName, Creature? ____visualAttacker)
    {
        try
        {
            if (!PowerVisualSystem.Settings.EnableSignatureMoves || !____shouldPlayAnimation ||
                ____attackerAnimName is not ("Attack" or "heavyAttack") ||
                __instance.ModelSource is not CardModel card || __instance.Attacker is not Creature who ||
                (____visualAttacker != null && ____visualAttacker != who) ||
                who.Player?.Character is not Ironclad || who.IsDead ||
                !PowerVisualSystem.Creatures.TryGetValue(who, out var visual) ||
                SignatureMoves.Resolve(card) is not string art || !Wired.TryAdd(__instance, new())) return;
            var cast = new SignatureCast(__instance,visual,art,____attackerAnimName, __instance.CardPlay?.IsFirstInSeries ?? true);
            __instance.WithAttackerFx(cast.StartBeat).WithHitVfxNode(cast.OnTarget);
        }
        catch(Exception e){ SignatureEffects.Warn(e); }
    }
}

internal sealed class SignatureCast(AttackCommand command,PowerVisualContext visual,string art,string trigger,bool firstPlay)
{
    private int _beat=-1;
    private string _phase="";
    private bool _active;
    private float _speed;
    internal Node2D? StartBeat()
    {
        _active=false;
        try
        {
            _phase=SignatureMoves.Phase(art,++_beat);
            _speed=SignatureMoves.Rate;
            _active=visual.Prepare(_phase,trigger,_speed);
            if(_active&&art=="fiend")visual.LightPyre(_beat);
            if(!_active || _speed>2 || !PowerVisualSystem.Settings.EnableCardEffects)return null;
            return SignatureEffects.Launch(visual,art,_phase,_beat,_speed,firstPlay);
        }
        catch(Exception e){ SignatureEffects.Warn(e);return null; }
    }
    internal Node2D? OnTarget(Creature target)
    {
        try
        {
            if(!_active || !PowerVisualSystem.Settings.EnableCardEffects || (_speed>2 && _beat>0))return null;
            var impact=SignatureEffects.Impact(visual,target,art,_phase,_beat,_speed);
            // Only replace a stock flash after the bespoke node is instantiated.
            // This call site precedes construction of DamageTargetData in v0.115.
            if(impact!=null && command.HitVfx is "vfx/vfx_attack_slash" or "vfx/vfx_attack_blunt" or "vfx/vfx_heavy_blunt" or "vfx/vfx_thrash")
                command.WithHitFx(null,command.HitSfx,command.TmpHitSfx);
            return impact;
        }
        catch(Exception e){ SignatureEffects.Warn(e);return null; }
    }
}

internal sealed partial class PowerVisualContext
{
    private string? _pending;
    private string? _source;
    private ulong _pendingFrame;
    private float _rate=1;
    internal bool IsLive => !_disposed && !_stopped && Alive() && !_creature.IsDead && Sprite.IsInsideTree();
    internal bool Prepare(string phase,string trigger,float rate)
    {
        _pending=null;
        if(!IsLive)return false;
        string name=SignatureMoves.Clip(phase,Mode);
        if(!_controller.HasAnimation(name)||!_animator.HasTrigger(name))return false;
        _pending=name;_source=trigger;_pendingFrame=Engine.GetProcessFrames();_rate=rate;
        return true;
    }
    // Native branches are local to our own actor. Keep the trigger and every
    // other mod's call to NCreature.SetAnimationTrigger completely unmodified.
    internal bool TakeSignature(string trigger,string clip)
    {
        if(_pending!=clip || trigger!=_source)return false;
        _pending=null;
        try {return _pendingFrame==Engine.GetProcessFrames() && IsLive;}
        catch(Exception e){SignatureEffects.Warn(e);return false;}
    }
    private void SignatureStarted(GodotObject track,string clip)
    {
        // Overlap the early windup, including interrupted chains. Fast uses the same
        // motion curve at the game's double rate. Queued idle time is computed later.
        try
        {
            track.Call("set_time_scale",_rate);
            bool link=clip.EndsWith("_rise")||clip.EndsWith("_fall")||clip.EndsWith("_up")||
                clip.EndsWith("_down")||clip.EndsWith("_press")||clip.EndsWith("_lift")||clip.EndsWith("_return");
            bool skill=SkillMoves.IsSkill(clip)||PowerMoves.IsPower(clip);
            track.Call("set_mix_duration",(link ? .06f : skill ? .065f : .043f)/_rate);
            if(skill)StartCastEffects(clip);
        }catch(Exception e){ SignatureEffects.Warn(e); }
    }
}

// Conflagration instantiates its large flame before calling AttackCommand.
// Color just those instances, synchronously within the card's opening code.
// Leave their lifetime, target lookup and all other sources of fire untouched.
[HarmonyPatch(typeof(Conflagration),"OnPlay")]
internal static class Invocation
{
    [ThreadStatic] internal static bool InSignature;
    private static void Prefix(Conflagration __instance,out bool __state)
    {
        __state=InSignature;InSignature=false;
        try {
            InSignature=SignatureEffects.Available && PowerVisualSystem.Settings.EnableCardEffects
                && PowerVisualSystem.Settings.EnableSignatureMoves && __instance.Owner?.Character is Ironclad
                && PowerVisualSystem.Creatures.TryGetValue(__instance.Owner.Creature,out var actor) && actor.IsLive;
        } catch(Exception e){SignatureEffects.Warn(e);}
    }
    private static void Finalizer(bool __state) => InSignature=__state;
}
[HarmonyPatch(typeof(NGroundFireVfx),nameof(NGroundFireVfx.Create))]
internal static class InvocationColor
{
    private static void Postfix(NGroundFireVfx? __result)
    {
        if(!Invocation.InSignature || __result==null)return;
        try{__result.Modulate=new Color(.76f,.09f,.21f,.29f);}
        catch(Exception e){ SignatureEffects.Warn(e); }
    }
}
