using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Cards;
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
    internal static readonly string[] Phases = ["ash","howl","strike","pommel","anger","headbutt","bash","break","unrelenting","thunder",
        "challenge","challenge_rise","thrash","thrash_fall","tear","tear_up","tear_down",
        "conflagration","conflagration_press","conflagration_lift","pair","pair_return","slam","fiend","fiend_return"];
    internal static readonly string[] Clips =
        (from m in new[]{"hiro_", "hiro_strength_", "hiro_witch_"} from n in Phases select m+n).Concat(from m in new[]{"hiro_","hiro_strength_","hiro_witch_"}
            from n in new[]{"n1_instant_pair","thrash_rise","fiend_ignite"} select m+n).ToArray();
    internal static string? Resolve(CardModel source) => source switch
    {
        AshenStrike => "ash", HowlFromBeyond => "howl",
        Bash => "bash", PommelStrike => "pommel", StrikeIronclad => "strike", Thunderclap => "thunder",
        TwinStrike => "pair",
        BodySlam => "slam",
        FiendFire => "fiend",
        FightMe => "challenge", TearAsunder => "tear", Conflagration => "conflagration", Break => "break",
        Thrash => "thrash", Unrelenting => "unrelenting", Headbutt => "headbutt", Anger => "anger",
        Bludgeon or Cinder or Mangle or Midnight or PactsEnd or PerfectedStrike or Stomp or Uppercut or GiantRock => "weighty",
        _ when source.Type==CardType.Attack => "swift", _ => null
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
    internal static bool Template(string phase)=>phase is "swift" or "weighty";
    internal static bool BodyOnly(string phase)=>Template(phase)||phase is "ash" or "howl";
    internal static string Clip(string phase, HiroVisualState mode) =>
        Template(phase) ? AsterNames.Prefix(mode)+(phase=="weighty"?"attack_heavy":"attack") :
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
        string? ____attackerAnimName, Creature? ____visualAttacker, float ____attackerAnimDelay)
    {
        try
        {
            if (!PowerVisualSystem.Settings.EnableSignatureMoves || !____shouldPlayAnimation ||
                ____attackerAnimName is not ("Attack" or "heavyAttack" or "Cast") ||
                (____attackerAnimName=="Cast" && __instance.ModelSource is not HowlFromBeyond) ||
                __instance.ModelSource is not CardModel card || __instance.Attacker is not Creature who ||
                (____visualAttacker != null && ____visualAttacker != who) ||
                who.Player?.Character is not Ironclad || who.IsDead ||
                !PowerVisualSystem.Creatures.TryGetValue(who, out var visual) ||
                SignatureMoves.Resolve(card) is not string art || !Wired.TryAdd(__instance, new())) return;
            if(art=="swift"&&____attackerAnimName=="heavyAttack")art="weighty";
            var cast = new SignatureCast(__instance,visual,card,art,____attackerAnimName, ____attackerAnimDelay, __instance.CardPlay?.IsFirstInSeries ?? true);
            __instance.WithAttackerFx(cast.StartBeat);
            if(Duet.Settings.AttackLight&&SignatureEffects.Available&&(!SignatureMoves.BodyOnly(art)||LightBook.Treatment(card.Id.Entry)==2))
                __instance.WithHitVfxNode(cast.OnTarget);
        }
        catch(Exception e){ SignatureEffects.Warn(e); }
    }
}

internal sealed class SignatureCast(AttackCommand command,PowerVisualContext visual,CardModel card,string art,string trigger,float delay,bool firstPlay)
{
    private int _beat=-1,_amount,_ordinal;
    private string _skin="default";
    private Dictionary<Creature,int>? _arrivals;
    private bool Painted => !SignatureMoves.BodyOnly(art)||LightBook.Treatment(card.Id.Entry)==2;
    private ulong _firstTick;
    private AsterBurst? _burst;
    private string _phase="",_inkPhase="";
    private bool _active;
    private float _speed;
    internal Node2D? StartBeat()
    {
        _active=false;
        try
        {
            SignatureEffects.CommandStarted(card);
            _speed=SignatureMoves.Rate;
            if(++_beat==0){
                _firstTick=Engine.GetProcessFrames();
                // A single strike can itself be replayed, or arrive while
                // a previous multi-hit card is still travelling. Give all
                // 39 authored attacks the same local instant-mode path.
                if(_speed>2 && LightBook.Treatment(card.Id.Entry)!=0)
                    _burst=visual.StartSeries(card,_firstTick);
            }
            var series=_speed>2&&_firstTick==Engine.GetProcessFrames()?_burst:null;
            _ordinal=series==null?_beat:series.Count++;
            _phase=SignatureMoves.Phase(art,_ordinal);
            if(_ordinal>0&&(_ordinal&1)==0&&art is "thrash" or "fiend")
                _phase=art=="thrash"?"thrash_rise":"fiend_ignite";
            _inkPhase=_phase;
            if(_ordinal>0&&series!=null){
                // The first two Twin Strike contacts already share a clip.
                // Each further arrival, including a replay, needs another cue.
                if(art!="pair"||_ordinal>=2)
                    series.Tail.Enqueue(SignatureMoves.Clip(_phase,visual.Mode));
                _phase=art=="pair"?"pair_return":art;
            }
            _active=visual.Prepare(_phase,trigger,_speed,delay,series);
            if(!Painted||!Duet.Settings.AttackLight||!SignatureEffects.Available)return null;
            if(_active&&art=="fiend")visual.LightPyre(_beat);
            if(!_active||!PowerVisualSystem.Settings.AttackLight)return null;
            var aim=CombatViews.Target(command)??command.CardPlay?.Target;
            _skin=SignatureEffects.Skin(visual);
            // An autoplay can be a return from Exhaust or another card's
            // instruction. Mark the automatic echo, never infer a pile move.
            _amount=card is HowlFromBeyond&&command.CardPlay?.IsAutoPlay==true
                ?1:SignatureEffects.Measure(card,aim,visual);
            if(_speed>2)return null;
            var launch=SignatureEffects.LitAttack(visual,card,art,_phase,_beat,_speed,firstPlay,aim,false,delay,_amount,_skin);
            if(launch!=null && _beat==0 && card is Whirlwind)
                Duet.Try("crosswind",()=>SignatureEffects.SettleWind(command.CardPlay));
            return launch;
        }
        catch(Exception e){ SignatureEffects.Warn(e);return null; }
    }
    internal Node2D? OnTarget(Creature target)
    {
        try
        {
            if(!_active || !PowerVisualSystem.Settings.AttackLight)return null;
            var series=_speed>2&&_firstTick==Engine.GetProcessFrames()?_burst:null;
            // Random and repeat attacks may call the attacker once for
            // several impacts. Number each victim independently within this play.
            _arrivals??=[];
            _arrivals.TryGetValue(target,out int seen);_arrivals[target]=seen+1;
            int hitIndex=Math.Max(seen,_ordinal);
            var impact=SignatureEffects.LitAttack(visual,card,art,_inkPhase,hitIndex,_speed,false,target,true,delay,_amount,_skin,series);
            // Only replace a stock flash after the bespoke node is instantiated.
            // This call site precedes construction of DamageTargetData in v0.115.
            bool matched=(card,command.HitVfx) switch {
                (Feed,"vfx/vfx_bite") or (MoltenFist,"vfx/vfx_molten_fist") or
                (IronWave,"vfx/vfx_flying_slash") or (Whirlwind,"vfx/vfx_giant_horizontal_slash") or
                (Hemokinesis,"vfx/vfx_bloody_impact")=>true,_=>false
            };
            if(impact!=null && (matched || command.HitVfx is "vfx/vfx_attack_slash" or "vfx/vfx_attack_blunt" or "vfx/vfx_heavy_blunt" or "vfx/vfx_thrash"))
                command.WithHitFx(null,command.HitSfx,command.TmpHitSfx);
            if(impact!=null){
                if(series!=null){
                    Duet.Try("join spark",()=>PowerVisualContext.MarkSpark(target,impact,hitIndex));
                    if(card is Whirlwind&&_beat==0)
                        Duet.Try("wind edge",()=>SignatureEffects.SettleWind(command.CardPlay));
                }
                if(card is Feed)ConfirmLight.Mark(command,target,impact);
                if(series!=null&&card is FightMe)visual.MarkChallenge(command.CardPlay);
                if(card is PerfectedStrike)Duet.Try("great slash contrast",()=>PowerVisualContext.TemperGreatSlash(target));
                else if(card is Cinder)Duet.Try("coal contrast",()=>PowerVisualContext.TemperCinder(target));
                else if(card is FiendFire)Duet.Try("pyre beat",()=>PowerVisualContext.MarkPyre(impact,target,series==null?0:hitIndex));
            }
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
    internal bool Prepare(string phase,string trigger,float rate,float delay=.15f,AsterBurst? burst=null)
    {
        _pending=null;
        if(!IsLive)return false;
        _attackDelay=delay;
        string name=N1Choose(SignatureMoves.Clip(phase,Mode),rate,burst);
        bool template=AsterCuts.Blows.TryGetValue(name,out var choice)&&choice.Key is "swift" or "weighty";
        if(!_controller.HasAnimation(name)||(!template&&!_animator.HasTrigger(name)))return false;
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
            InSignature=SignatureEffects.Available && PowerVisualSystem.Settings.AttackLight
                && PowerVisualSystem.Settings.EnableSignatureMoves && __instance.Owner?.Character is Ironclad
                && PowerVisualSystem.Creatures.TryGetValue(__instance.Owner.Creature,out var actor) && actor.IsLive;
        } catch(Exception e){SignatureEffects.Warn(e);}
    }
    private static void Finalizer(bool __state) => InSignature=__state;
}
[HarmonyPatch(typeof(NGroundFireVfx),nameof(NGroundFireVfx.Create))]
internal static class InvocationColor
{
    private sealed class Ignite {internal ulong Frame;internal int Count;}
    private static readonly ConditionalWeakTable<Creature,Ignite> Plumes=new();
    private static void Postfix(Creature __0,NGroundFireVfx? __result)
    {
        if(!Invocation.InSignature || __result==null)return;
        try{
            float light=.29f;
            if(SignatureMoves.Rate>2&&__0!=null&&__0.IsEnemy){
                // One Two Punch can run two complete casts on the same
                // screen frame. Limit the broad background layer per
                // target, not the individual ring on each real impact.
                ulong frame=Engine.GetProcessFrames();
                var seen=Plumes.GetValue(__0,static _=>new Ignite());
                if(seen.Frame!=frame){seen.Frame=frame;seen.Count=0;}
                float rank=++seen.Count;
                light=rank==1?.24f:.068f/(rank*rank);
                __result.SetMeta("hiro_ignition",true);
            }
            __result.Modulate=new Color(.76f,.09f,.21f,light);
        }
        catch(Exception e){ SignatureEffects.Warn(e); }
    }
}
