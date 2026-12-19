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
            Settings=raw!=null?PowerVisualSettings.Read(raw):new();
            GD.Print("[HiroIronclad] Presentation "+Settings.PresentationMode+", style="+Settings.CardArtStyle);
        }
        catch(Exception e) {
            Settings=new();
            try{
                if(UserFiles.ReadPrevious() is string previous){
                    Settings=PowerVisualSettings.Read(previous);
                    GD.PushWarning("[HiroIronclad] Invalid settings. Using previous copy. "+e.Message);return;
                }
            }catch(Exception){/* Broken backup or inaccessible profile: use full mode. */}
            GD.PushWarning("[HiroIronclad] Invalid visual settings. Full mode restored. "+e.Message);
        }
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
        context.BindInterleave(animator,graph);
        // AnimState tests conditions in insertion order. Select an armed card
        // on the very same native trigger before any generic form branch.
        // This works even when another mod precompiled SetAnimationTrigger.
        foreach(var (state,id,_) in graph.Actions)
        {
            if(!id.StartsWith("hiro_",StringComparison.Ordinal))continue;
            if(PowerMoves.IsPower(id))
            {
                animator.AddAnyState("PowerUp",state,()=>context.TakeCast(id));
                if(AsterNames.Canonical(id)=="hiro_power_plain")
                    animator.AddAnyState("Cast",state,()=>context.TakeCast(id));
                continue;
            }
            if(SkillMoves.IsSkill(id))
            {
                animator.AddAnyState("Cast",state,()=>context.TakeCast(id));
                continue;
            }
            // Howl uses Cast. Its instant auto-play can arrive while another
            // blade is airborne. Only TakeSignature's exact armed clip claims it.
            if(AsterNames.Canonical(id)=="hiro_howl"||AsterCuts.Blows.ContainsKey(id)||AsterNames.Canonical(id)=="hiro_n1_instant_pair")
                animator.AddAnyState("Cast",state,()=>context.TakeSignature("Cast",id));
            animator.AddAnyState("Attack",state,()=>context.TakeSignature("Attack",id));
            animator.AddAnyState("heavyAttack",state,()=>context.TakeSignature("heavyAttack",id));
        }
        context.BindAsterImpact(animator,graph);
        context.BindMoments(animator,graph);
        context.BindLastStand(animator,graph);
        context.BindReprise(animator,graph);
        context.BindN1(animator,graph);
        foreach(var (state,trigger,condition) in graph.Actions)
        {
            if((trigger is "PowerUp" or "Cast") && PowerMoves.Enabled)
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
    private MegaAnimationState _state;
    private MegaSkeleton _skeleton;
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
    private bool _subscribed;
    internal void Subscribe()
    {
        if(_subscribed)return;
        _subscribed=true;
        SubscribeMoments();
        _creature.PowerApplied+=Applied;_creature.PowerIncreased+=Increased;_creature.PowerDecreased+=Decreased;_creature.PowerRemoved+=Removed;
        _creature.CurrentHpChanged+=Hp;_creature.MaxHpChanged+=Hp;_creature.Died+=Died;_creature.Revived+=Revived;
        _controller.ConnectAnimationStarted(_started);_controller.ConnectAnimationEvent(_event);
        foreach(var power in _creature.Powers)Listen(power);
        Sprite.TreeExiting+=LeaveTree;
        Safe(ApplyAppearance);
    }

    // Skin Changer reparents the visuals under a transform node. Release all
    // combat subscriptions on exit, even if the sprite never comes back.
    private void LeaveTree()
    {
        if (Alive()) Sprite.TreeEntered += ReenterTree;
        Unsubscribe();
    }

    private void ReenterTree()
    {
        Sprite.TreeEntered -= ReenterTree;
        if (!Alive() || !Sprite.HasMeta("hiro_ironclad_skin") ||
            Sprite.GetParent() is not NCreatureVisuals visuals) return;

        // Only restore the same actor. A replacement may already own the slot.
        Node? owner = visuals.GetParent();
        while (owner != null && owner is not NCreature) owner = owner.GetParent();
        if (owner is not NCreature actor || actor.Entity != _creature || actor.Visuals != visuals ||
            PowerVisualSystem.Creatures.TryGetValue(_creature, out _) ||
            PowerVisualSystem.Animators.TryGetValue(_animator, out _)) return;

        try
        {
            _skeleton = _controller.GetSkeleton() ?? throw new InvalidOperationException("Missing skeleton");
            _state = _controller.GetAnimationState();
            _disposed = false;
            PowerVisualSystem.Creatures.Add(_creature, this);
            PowerVisualSystem.Animators.Add(_animator, this);
            Subscribe();
        }
        catch (Exception e)
        {
            Unsubscribe();
            GD.PushWarning("[HiroIronclad] Cannot resume actor: " + e.Message);
        }
    }

    private void Unsubscribe()
    {
        if(_disposed)return;
        _subscribed=false;
        ReleaseLight();
        UnsubscribeMoments();
        ClearPowerEvents();
        _disposed=true; _pending=null; _openPlays.Clear(); _startingCast=null;
        _creature.PowerApplied-=Applied;_creature.PowerIncreased-=Increased;_creature.PowerDecreased-=Decreased;_creature.PowerRemoved-=Removed;
        _creature.CurrentHpChanged-=Hp;_creature.MaxHpChanged-=Hp;_creature.Died-=Died;_creature.Revived-=Revived;
        Sprite.TreeExiting-=LeaveTree;
        _controller.DisconnectAnimationStarted(_started);_controller.DisconnectAnimationEvent(_event);
        if (PowerVisualSystem.Creatures.TryGetValue(_creature, out var current) && current == this)
            PowerVisualSystem.Creatures.Remove(_creature);
        if(PowerVisualSystem.Animators.TryGetValue(_animator,out var owner)&&ReferenceEquals(owner,this))
            PowerVisualSystem.Animators.Remove(_animator);
        // GetAnimationState and GetSkeleton are shared handles owned by the
        // live sprite. A skin may temporarily move this subtree while other
        // consumers still use those same handles. Only transient entries and
        // animation wrappers obtained during sampling are ours to dispose.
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
        MotifChanged(p);
    }
    private void Increased(PowerModel p,int change,bool silent){if(Relevant(p))Safe(()=>Changed(p is StrengthPower&&change>0));MotifChanged(p);}
    private void Decreased(PowerModel p,bool silent){if(Relevant(p))Safe(()=>Changed(false));MotifChanged(p);}
    private void Removed(PowerModel p){Forget(p);MotifChanged(p,true);if(Relevant(p))Safe(()=>Changed(false));if(p is BarricadePower)Duet.Try("wall",()=>HideMoment("rp_bastion"));}
    private void Changed(bool positiveStrength)
    {
        // The combat resolver removes powers between OnCombatEnded and the
        // reward pane. Keep the last *visual* form through the bow in this room.
        if(_won)return;
        if(!Alive())return;
        bool wasDemon=_demon;int previous=_strength;
        _strength=_creature.GetPowerAmount<StrengthPower>();_demon=_creature.GetPowerAmount<DemonFormPower>()>0;
        _level=PowerVisualSystem.Settings.Level(_strength);
        if(_stopped||_creature.IsDead||_fallenForm.HasValue){ApplyAppearance();return;}
        if(_demon&&!wasDemon)
        {
            _crownReveal=ShowingPower(typeof(MegaCrit.Sts2.Core.Models.Cards.DemonForm));
            Crown(previous);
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
            if(!_demon&&(Neutral()||AsterCuts.Posing(current)||AsterNames.Canonical(current) is "cast" or "n1_cast"))
                _animator.SetTrigger(previous>0?"a3_temper":"HiroStrengthGain");
            else {
                if(Plan.PowerLight)Glint();
                if(!_demon&&previous<=0)FinishInNewForm(late:true);
            }
            ApplyAppearance();
        }
        else if(!_demon&&previous>0&&_strength<=0&&Neutral()){
            ApplyAppearance();_animator.SetTrigger("a3_sheathe");
        }
        else {ApplyAppearance();Refresh(null);}
    }
    private bool Alive()=>GodotObject.IsInstanceValid(Sprite)&&!Sprite.IsQueuedForDeletion();
    private string? Current()=>_state.GetCurrentAnimationName();
    private void Hp(int previous,int value)=>Safe(()=>LastStandHp(previous,value));
    private void Died(Creature _) =>Safe(()=>{_fallenForm??=ImpactForm;_stopped=true;_transforming=false;ReleaseLight();CancelPowerBeats();_openPlays.Clear();_startingCast=null;ApplyAppearance();_state.SetAnimation("power_clear",false,2);});
    private void Revived(Creature actor) =>Safe(()=>LastStandRevived(actor));
    private void OnStarted(GodotObject track)
    {
        if(track.Call("get_track_index").AsInt32()!=0)return;
        var entry=new MegaTrackEntry(track);string? clip=entry.GetAnimationName();
        if(clip?.StartsWith("reprise_",StringComparison.Ordinal)!=true)HideMoment("rp_gesture");
        if(clip?.StartsWith("duet_",StringComparison.Ordinal)==true)MomentStarted(track,clip);
        if(clip?.StartsWith("reprise_",StringComparison.Ordinal)==true)Duet.Try("gesture",()=>RepriseStarted(track,clip));
        if(clip?.StartsWith("hiro_",StringComparison.Ordinal)==true) SignatureStarted(track,clip);
        N1Started(track,clip);
        if(AsterNames.Canonical(clip) is "die" or "reprise_fall" or "n1_fall" or "relaxed_loop") {_stopped=true;_transforming=false;CancelPowerBeats();_openPlays.Clear();_startingCast=null;ApplyAppearance();_state.SetAnimation("power_clear",false,2);return;}
        if(_transforming&&!AsterNames.IsCrown(clip)){
            bool crossing=false;
            Duet.Try("reveal on follow-up",()=>crossing=PassCrownToCard(track,clip));
            if(!crossing)_crownReveal=false;
            // The power has already resolved. Keep the costume correct even
            // if the incoming card is itself interrupted before the next tick.
            _transforming=false;
            ApplyAppearance();
        }
        GC.KeepAlive(track);
    }
    private void OnEvent(GodotObject evt)
    {
        var signal=new MegaEvent(evt);
        using var details=signal.GetData();
        string name=details.GetEventName();
        if(name is "n1_cross" or "n1_bash_contact" or "n1_arc_contact" or "n1_light_arc")N1Contact();
        else if(name=="n1_guarded")AsterCastContact();
        else if(name=="n1_lowered")LiftAfterRecovery();
        if(name=="witch_reveal"&&_demon)
        {
            if(_burst is {IsCrown:true} bridge){
                if(bridge.Revealed)return;
                bridge.Revealed=true;
            }else if(AsterNames.IsCrown(Current())){
                using var reveal=_state.GetCurrent(0);
                reveal?.SetTimeScale(1);
            }
            SetSkin("witch",true);SetAura("witch_aura_loop");
            Duet.Try("coronation",Wardrobe);
            if(_crownReveal)Respond("crown_reveal");
            _crownReveal=false;
        }
        else if(name=="witch_complete"&&_demon)CompleteCrown();
        else if(name=="hiro_cue" && PowerVisualSystem.Settings.AttackLight && (_demon || _strength>0 || Current()=="hiro_anger"))Glint();
        else if(name=="strength_release"&&Plan.PowerLight)Glint();
        else if((name=="power_slash"||name=="witch_slash")&&Plan.AttackLight)Glint();
    }
    // A mixed-out entry can complete while a replay of the same animation
    // owns track zero. Godot wraps an entry again on get_current(), so use
    // the playhead, not wrapper equality, to reject the outgoing callback.
    internal bool LiveCompletion(GodotObject track)
    {
        if(track.Call("get_track_index").AsInt32()!=0)return false;
        var name=Current();
        if(!Casting(name)&&!Cutting(name))return true;
        if(new MegaTrackEntry(track).GetAnimationName()!=name)return true;
        using var live=_state.GetCurrent(0);
        return live==null||live.BoundObject.Call("get_track_time").AsSingle()+.0001f>=live.GetAnimationEnd();
    }
    internal void Completed(GodotObject track)
    {
        if(!LiveCompletion(track))return;
        var entry=new MegaTrackEntry(track);string? clip=entry.GetAnimationName();
        if(AsterNames.IsCrown(clip)&&_demon){_transforming=false;ApplyAppearance();}
        Refresh(clip);GC.KeepAlive(track);
    }
    private void Refresh(string? completed)
    {
        // During synchronous rescue HP crosses the idle thresholds before
        // Revive is issued. Preserve the live pose until the recovery begins.
        if(!Alive()||_creature.IsDead||_stopped||_won||_fallenForm.HasValue)return;
        if(_graph.ShouldRefresh(Current(),completed))_animator.SetTrigger("Idle");
    }
    private void ApplyAppearance()
    {
        if(!Alive())return;
        if(_transforming||(_demon&&CrownQueued&&!_stopped))return; // The authored reveal event controls the morph.
        var mode=_stopped&&_fallenForm.HasValue?ImpactForm:Mode;
        SetSkin(mode==HiroVisualState.WitchForm?"witch":mode==HiroVisualState.Strengthened?"strength":"default",mode==HiroVisualState.WitchForm);
        SetAura(_stopped||_creature.IsDead?"power_clear":mode==HiroVisualState.WitchForm?"witch_aura_loop":mode==HiroVisualState.Strengthened?"strength_aura_loop":"power_clear");
        if(_arrived)Duet.Try("attire",Wardrobe);
    }
    private string _aura="";
    private int _petalCap=-1;
    private void SetAura(string name)
    {
        if(!Plan.EnableAmbientEffects)name="power_clear";
        if(_aura!=name){_state.SetAnimation(name,name!="power_clear",1);_aura=name;}
        // Adjustable density, bounded at eight. Bone/tween work stays in Spine;
        // this updates only on actual power/state events, with no process loop.
        int count=name=="power_clear"?0:name=="witch_aura_loop"?Math.Min(6+_level,8):_level==0?1:_level==1?3:_level==2?5:8;
        count=Math.Min(count,PowerVisualSystem.Settings.MaxAmbientPetals);
        if(_petalCap!=count){_state.SetAnimation("power_petals_cap_"+count,false,3);_petalCap=count;}
    }
    private void SetSkin(string skin,bool horns)
    {
        if(_skin!=skin){_skeleton.BoundObject.Call("set_skin_by_name",skin);_skin=skin;}
        // The new horns are weighted to the moving 03B skull and are
        // revealed by the authored slot timelines. Leave the old head bare.
        foreach(string horn in new[]{"witch_horn_left","witch_horn_right"})_skeleton.BoundObject.Call("set_attachment",horn,"");
    }
    internal void Glint()
    {
        if(Plan.EnableFlashes&&Alive()&&!_stopped&&!_creature.IsDead)_state.SetAnimation("cast_glint",false,2);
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
    {
        if(!PowerVisualSystem.Animators.TryGetValue(__instance,out var context))return true;
        try{return context.LiveCompletion(track);}
        catch(Exception error)
        {
            GD.PushWarning("[HiroIronclad] Replay check skipped: "+error.Message);
            return ShouldProcess(true,track.Call("get_track_index").AsInt32());
        }
    }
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
