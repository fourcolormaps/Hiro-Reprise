using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.Json;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Vfx.Forms;

namespace HiroIronclad;

internal static class PowerVisualSystem
{
    internal static readonly ConditionalWeakTable<Creature, PowerVisualContext> Creatures = new();
    internal static readonly ConditionalWeakTable<CreatureAnimator, PowerVisualContext> Animators = new();
    internal static PowerVisualSettings Settings = new();
    internal static void LoadSettings()
    {
        try
        {
            string? raw=UserFiles.ReadPreferences();
            Settings=raw!=null ? JsonSerializer.Deserialize<PowerVisualSettings>(raw)??new() : new();
            Settings.Validate();
        }
        catch(Exception e) { Settings=new();GD.PushWarning("[HiroIronclad] Invalid visual settings; defaults restored: "+e.Message); }
    }
    internal static bool TryBuild(MegaSprite controller, Creature creature, List<(AnimState,string)> actions, out CreatureAnimator? animator)
    {
        animator=null;
        foreach(string clip in new[]{"witch_transform","strength_gain","strength_idle_loop","witch_idle_loop","strength_attack","witch_attack","strength_attack_heavy","witch_attack_heavy","power_clear","cast_glint","power_petals_cap_0","power_petals_cap_8"})
            if(!controller.HasAnimation(clip))return false;
        var sprite=(Node2D)controller.BoundObject;
        var context=new PowerVisualContext(creature,sprite,controller);
        var graph=new PowerStateGraph(creature.GetHpPercentRemaining,()=>context.Mode,actions);
        animator=new CreatureAnimator(graph.Initial,controller);
        foreach(var (state,condition) in graph.Idles)animator.AddAnyState("Idle",state,condition);
        // AnimState tests conditions in insertion order. Select an armed card
        // on the very same native trigger before any generic form branch.
        // This works even when another mod precompiled SetAnimationTrigger.
        foreach(var (state,id,_) in graph.Actions)
        {
            if(!id.StartsWith("hiro_",StringComparison.Ordinal))continue;
            if(PowerMoves.IsPower(id))
            {
                animator.AddAnyState("PowerUp",state,()=>context.TakeCast(id));
                continue;
            }
            if(SkillMoves.IsSkill(id))
            {
                animator.AddAnyState("Cast",state,()=>context.TakeCast(id));
                continue;
            }
            animator.AddAnyState("Attack",state,()=>context.TakeSignature("Attack",id));
            animator.AddAnyState("heavyAttack",state,()=>context.TakeSignature("heavyAttack",id));
        }
        context.BindMoments(animator,graph);
        context.BindReprise(animator,graph);
        foreach(var (state,trigger,condition) in graph.Actions)
        {
            if(trigger=="PowerUp" && PowerMoves.Enabled)
                animator.AddAnyState(trigger,state,()=>context.AllowGenericPowerUp() && (condition?.Invoke()??true));
            else animator.AddAnyState(trigger,state,condition);
        }
        animator.AddAnyState("HiroStrengthGain",graph.Gain);
        animator.AddAnyState("HiroWitchTransform",graph.Transform);
        animator.AddAnyState("Dead",graph.Dead);animator.AddAnyState("Relaxed",graph.Relaxed);
        context.Bind(animator,graph);
        Creatures.Remove(creature);Creatures.Add(creature,context);Animators.Add(animator,context);
        context.Subscribe();
        GD.Print("[HiroIronclad] Full-body visual graph bound: Normal / Strengthened / WitchTransformation / WitchForm.");
        return true;
    }
    internal static void CastGlint(Node2D sprite)
    {
        if(sprite.GetParent() is not NCreatureVisuals) return;
        foreach(var pair in Creatures)
            if(pair.Value.Sprite==sprite){pair.Value.Glint();return;}
    }
}

internal sealed partial class PowerVisualContext
{
    private readonly Creature _creature;
    internal readonly Node2D Sprite;
    private readonly MegaSprite _controller;
    private readonly MegaAnimationState _state;
    private readonly MegaSkeleton _skeleton;
    private CreatureAnimator _animator=null!;
    private PowerStateGraph _graph=null!;
    private bool _demon, _transforming, _stopped, _disposed;
    private int _strength, _level;
    private string _skin="";
    private readonly Callable _started, _event;
    internal HiroVisualState Mode => PowerStateGraph.Resolve(_strength,_demon,_transforming,_stopped||_creature.IsDead);
    internal PowerVisualContext(Creature creature,Node2D sprite,MegaSprite controller)
    {
        _creature=creature;Sprite=sprite;_controller=controller;
        _state=controller.GetAnimationState();
        _skeleton=controller.GetSkeleton()??throw new InvalidOperationException("Power visuals require a ready skeleton.");
        _strength=creature.GetPowerAmount<StrengthPower>();_demon=creature.GetPowerAmount<DemonFormPower>()>0;
        _level=PowerVisualSystem.Settings.Level(_strength);
        _started=Callable.From<GodotObject,GodotObject,GodotObject>((_,__,track)=>Safe(()=>OnStarted(track)));
        _event=Callable.From<GodotObject,GodotObject,GodotObject,GodotObject>((_,__,___,evt)=>Safe(()=>OnEvent(evt)));
    }
    internal void Bind(CreatureAnimator animator,PowerStateGraph graph){_animator=animator;_graph=graph;}
    internal void Subscribe()
    {
        SubscribeMoments();
        _creature.PowerApplied+=Applied;_creature.PowerIncreased+=Increased;_creature.PowerDecreased+=Decreased;_creature.PowerRemoved+=Removed;
        _creature.CurrentHpChanged+=Hp;_creature.MaxHpChanged+=Hp;_creature.Died+=Died;_creature.Revived+=Revived;
        _controller.ConnectAnimationStarted(_started);_controller.ConnectAnimationEvent(_event);
        foreach(var power in _creature.Powers)Listen(power);
        Sprite.TreeExiting+=Unsubscribe;
        Safe(ApplyAppearance);
    }
    private void Unsubscribe()
    {
        if(_disposed)return;
        UnsubscribeMoments();
        ClearPowerEvents();
        _disposed=true; _pending=null; _openPlays.Clear(); _startingCast=null;
        _creature.PowerApplied-=Applied;_creature.PowerIncreased-=Increased;_creature.PowerDecreased-=Decreased;_creature.PowerRemoved-=Removed;
        _creature.CurrentHpChanged-=Hp;_creature.MaxHpChanged-=Hp;_creature.Died-=Died;_creature.Revived-=Revived;
        Sprite.TreeExiting-=Unsubscribe;
        _controller.DisconnectAnimationStarted(_started);_controller.DisconnectAnimationEvent(_event);
        PowerVisualSystem.Creatures.Remove(_creature);PowerVisualSystem.Animators.Remove(_animator);
        _state.Dispose();_skeleton.Dispose();
    }
    private static bool Relevant(PowerModel power)=>power is StrengthPower or DemonFormPower;
    private void Safe(Action action)
    {
        if(_disposed)return;
        try{action();}
        catch(Exception e)
        {
            // Visual exceptions must never escape into PowerCmd/card execution.
            _stopped=true;_transforming=false;_demon=false;_strength=0;
            try
            {
                SetSkin("default",false);
                for(int i=1;i<=3;i++)_state.BoundObject.Call("clear_track",i);
            }
            catch { /* owner may already be invalidating during scene teardown */ }
            GD.PushWarning("[HiroIronclad] Power visual context disabled safely: "+e.Message);
            Unsubscribe();
        }
    }
    private void Applied(PowerModel p){
        Listen(p);
        if(Relevant(p))Safe(()=>Changed(p is StrengthPower));
        if(p is TankPower)Duet.Try("shelter",TankBegan);
        if(p is BarricadePower)Duet.Try("wall",Wardrobe);
    }
    private void Increased(PowerModel p,int change,bool silent){if(Relevant(p))Safe(()=>Changed(p is StrengthPower&&change>0));}
    private void Decreased(PowerModel p,bool silent){if(Relevant(p))Safe(()=>Changed(false));}
    private void Removed(PowerModel p){Forget(p);if(Relevant(p))Safe(()=>Changed(false));if(p is BarricadePower)Duet.Try("wall",()=>HideMoment("rp_bastion"));}
    private void Changed(bool positiveStrength)
    {
        // The combat resolver removes powers between OnCombatEnded and the
        // reward pane. Keep the last *visual* form through the bow in this room.
        if(_won)return;
        if(!Alive())return;
        bool wasDemon=_demon;int previous=_strength;
        _strength=_creature.GetPowerAmount<StrengthPower>();_demon=_creature.GetPowerAmount<DemonFormPower>()>0;
        _level=PowerVisualSystem.Settings.Level(_strength);
        if(_stopped||_creature.IsDead){ApplyAppearance();return;}
        if(_demon&&!wasDemon)
        {
            _crownReveal=ShowingPower(typeof(MegaCrit.Sts2.Core.Models.Cards.DemonForm));
            _transforming=true;
            _animator.SetTrigger("HiroWitchTransform");
            GD.Print("[HiroIronclad] WitchTransformation started from successful DemonForm power.");
        }
        else if(!_demon&&wasDemon)
        {
            _transforming=false;ApplyAppearance();_animator.SetTrigger("Idle");
        }
        else if(positiveStrength&&_strength>previous&&_strength>0)
        {
            string? current=Current();
            // Never replace an attack/hit/death or replay the witch transformation.
            if(!_demon&&(PowerStateGraph.IsIdle(current)||current=="cast"))_animator.SetTrigger("HiroStrengthGain");
            else Glint();
            ApplyAppearance();
        }
        else {ApplyAppearance();Refresh(null);}
    }
    private bool Alive()=>GodotObject.IsInstanceValid(Sprite)&&!Sprite.IsQueuedForDeletion();
    private string? Current()=>_state.GetCurrentAnimationName();
    private void Hp(int _,int __)=>Safe(()=>Refresh(null));
    private void Died(Creature _) =>Safe(()=>{_stopped=true;_transforming=false;CancelPowerBeats();_openPlays.Clear();_startingCast=null;ApplyAppearance();_state.SetAnimation("power_clear",false,2);});
    private void Revived(Creature _) =>Safe(()=>{_stopped=false;Changed(false);_animator.SetTrigger("Idle");Duet.Try("recall",Recalled);});
    private void OnStarted(GodotObject track)
    {
        if(track.Call("get_track_index").AsInt32()!=0)return;
        var entry=new MegaTrackEntry(track);string? clip=entry.GetAnimationName();
        if(clip?.StartsWith("reprise_",StringComparison.Ordinal)!=true)HideMoment("rp_gesture");
        if(clip?.StartsWith("duet_",StringComparison.Ordinal)==true)MomentStarted(track,clip);
        if(clip?.StartsWith("reprise_",StringComparison.Ordinal)==true)Duet.Try("gesture",()=>RepriseStarted(track,clip));
        if(clip?.StartsWith("hiro_",StringComparison.Ordinal)==true) SignatureStarted(track,clip);
        if(clip is "die" or "reprise_fall" or "relaxed_loop") {_stopped=true;_transforming=false;CancelPowerBeats();_openPlays.Clear();_startingCast=null;ApplyAppearance();_state.SetAnimation("power_clear",false,2);return;}
        if(_transforming&&clip!="witch_transform") {_crownReveal=false;_transforming=false;ApplyAppearance();}
        GC.KeepAlive(track);
    }
    private void OnEvent(GodotObject evt)
    {
        var signal=new MegaEvent(evt);
        using var details=signal.GetData();
        string name=details.GetEventName();
        if(name=="witch_reveal"&&_demon)
        {
            SetSkin("witch",true);SetAura("witch_aura_loop");
            Duet.Try("coronation",Wardrobe);
            if(_crownReveal)Respond("crown_reveal");
            _crownReveal=false;
        }
        else if(name=="witch_complete"&&_demon){_transforming=false;ApplyAppearance();}
        else if(name=="hiro_cue" && PowerVisualSystem.Settings.EnableCardEffects && (_demon || _strength>0 || Current()=="hiro_anger"))Glint();
        else if(name=="strength_release")Glint();
        else if(name=="power_slash"||name=="witch_slash")Glint();
    }
    internal void Completed(GodotObject track)
    {
        if(track.Call("get_track_index").AsInt32()!=0)return;
        var entry=new MegaTrackEntry(track);string? clip=entry.GetAnimationName();
        if(clip=="witch_transform"&&_demon){_transforming=false;ApplyAppearance();}
        Refresh(clip);GC.KeepAlive(track);
    }
    private void Refresh(string? completed)
    {
        if(!Alive()||_creature.IsDead||_stopped||_won)return;
        if(_graph.ShouldRefresh(Current(),completed))_animator.SetTrigger("Idle");
    }
    private void ApplyAppearance()
    {
        if(!Alive())return;
        if(_transforming)return; // The authored reveal event controls the morph.
        var mode=Mode;
        SetSkin(mode==HiroVisualState.WitchForm?"witch":mode==HiroVisualState.Strengthened?"strength":"default",mode==HiroVisualState.WitchForm);
        SetAura(_stopped||_creature.IsDead?"power_clear":mode==HiroVisualState.WitchForm?"witch_aura_loop":mode==HiroVisualState.Strengthened?"strength_aura_loop":"power_clear");
        if(_arrived)Duet.Try("attire",Wardrobe);
    }
    private string _aura="";
    private void SetAura(string name)
    {
        if(_aura!=name){_state.SetAnimation(name,name!="power_clear",1);_aura=name;}
        // Adjustable density, bounded at eight. Bone/tween work stays in Spine;
        // this updates only on actual power/state events, with no process loop.
        int count=name=="power_clear"?0:name=="witch_aura_loop"?Math.Min(6+_level,8):_level==0?1:_level==1?3:_level==2?5:8;
        count=Math.Min(count,PowerVisualSystem.Settings.MaxAmbientPetals);
        _state.SetAnimation("power_petals_cap_"+count,false,3);
    }
    private void SetSkin(string skin,bool horns)
    {
        if(_skin!=skin){_skeleton.BoundObject.Call("set_skin_by_name",skin);_skin=skin;}
        foreach(string horn in new[]{"witch_horn_left","witch_horn_right"})_skeleton.BoundObject.Call("set_attachment",horn,horns?horn:"");
    }
    internal void Glint()
    {
        if(Alive()&&!_stopped&&!_creature.IsDead)_state.SetAnimation("cast_glint",false,2);
    }
}

// The installed native animator does not itself filter track IDs. Ambient FX
// completion must never advance the main action state or truncate a slash.
[HarmonyPatch]
internal static class HiroMainTrackCompletionPatch
{
    private static MethodBase TargetMethod()=>AccessTools.Method(typeof(CreatureAnimator),"OnAnimationCompleted")
        ??throw new MissingMethodException("CreatureAnimator.OnAnimationCompleted");
    internal static bool ShouldProcess(bool tracked,int trackIndex)=>!tracked||trackIndex==0;
    private static bool Prefix(CreatureAnimator __instance,[HarmonyArgument(2)] GodotObject track)
        =>ShouldProcess(PowerVisualSystem.Animators.TryGetValue(__instance,out _),track.Call("get_track_index").AsInt32());
}

[HarmonyPatch(typeof(NDemonFormVfx),nameof(NDemonFormVfx.Create))]
internal static class HiroDemonFormVfxPatch
{
    private static bool Prefix(Creature target,ref NDemonFormVfx? __result)
    {
        if(!PowerVisualSystem.Creatures.TryGetValue(target,out _))return true;
        // The installed game explicitly accepts a null VFX result. Power timing,
        // stacking and per-turn strength gain remain in the original power class.
        __result=null;return false;
    }
}
