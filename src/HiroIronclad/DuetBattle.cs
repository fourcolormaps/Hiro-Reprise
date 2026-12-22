using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Rooms;

namespace HiroIronclad;

internal sealed partial class PowerVisualContext
{
    private bool _arrived,_won;
    private int _lastLoss;
    private ulong _hurtStamp;
    private bool HardBlow()=>_creature.GetHpPercentRemaining()<=.25||
        (Engine.GetProcessFrames()-_hurtStamp<=4 && _lastLoss>=Math.Max(7,_creature.MaxHp*.1));
    private ulong? _healingFrame;
    internal bool TimeReversal;
    internal bool HealingVisible=>(_healingFrame==Engine.GetProcessFrames()&&_overlays.TryGetValue("restore",out var n)&&Showable(n))||
        (_recallFrame==Engine.GetProcessFrames()&&_overlays.TryGetValue("rp_catch",out var a)&&Showable(a));
    internal float HealingCrossAlpha=>_won||_recallFrame==Engine.GetProcessFrames()?.085f:.23f;
    private readonly Dictionary<string,Node2D> _overlays=new();
    private bool IsActor()=>IsLive && NCombatRoom.Instance?.GetCreatureNode(_creature)?.Visuals==Sprite.GetParent();
    private bool Neutral()=>!_won&&(PowerStateGraph.IsIdle(Current())||InGesture())&&!_transforming;
    private HiroVisualState VariantMode=>Mode==HiroVisualState.WitchTransformation ? HiroVisualState.WitchForm : Mode;
    internal void BindMoments(CreatureAnimator animator,PowerStateGraph graph)
    {
        foreach(var (form,stem) in new[]{(HiroVisualState.Normal,"duet_"),(HiroVisualState.Strengthened,"duet_strength_"),(HiroVisualState.WitchForm,"duet_witch_")})
        {
            void Add(string name,string signal,Func<bool> enabled)
            {
                if(!_controller.HasAnimation(stem+name))return;
                var action=new AnimState(stem+name);
                if(name=="win"&&_controller.HasAnimation(stem+"quiet_loop"))
                    action.AddNextState(new AnimState(stem+"quiet_loop",true));
                else foreach(var (idle,test) in graph.Idles)action.AddNextState(idle,test);
                animator.AddAnyState(signal,action,()=>enabled()&&VariantMode==form&&!_stopped&&(!_won||name=="win"));
            }
            Add("arrival","DuetArrival",()=>Duet.Settings.EnablePrologue);
            Add("parry","DuetParry",()=>Duet.Settings.EnableGuardAndHurt);
            Add("break_guard","DuetBreak",()=>Duet.Settings.EnableGuardAndHurt);
            Add("guard_stagger","Hit",()=>Duet.Settings.EnableGuardAndHurt&&GuardStillRaised());
            Add("stagger","Hit",()=>Duet.Settings.EnableGuardAndHurt&&HardBlow());
            Add("mend_low","DuetMend",()=>Duet.Settings.EnableHealingBloom && _graph.DesiredIdle==PowerStateGraph.IdleName(form,.20));
            Add("mend_critical","DuetMend",()=>Duet.Settings.EnableHealingBloom && _graph.DesiredIdle==PowerStateGraph.IdleName(form,.05));
            Add("mend","DuetMend",()=>Duet.Settings.EnableHealingBloom && _graph.DesiredIdle==PowerStateGraph.IdleName(form,1));
            Add("win","DuetWin",()=>Duet.Settings.EnableCurtainCall);
        }
    }
    private void SubscribeMoments()
    {
        _creature.CurrentHpChanged+=NoticeLoss;
        _creature.BlockChanged+=BlockUpdated;
        CombatManager.Instance.CombatBegan+=Enter;
        CombatManager.Instance.CombatWon+=Conclude;
    }
    private void UnsubscribeMoments()
    {
        _creature.CurrentHpChanged-=NoticeLoss;
        _creature.BlockChanged-=BlockUpdated;
        EndReprise();
        CombatManager.Instance.CombatBegan-=Enter;
        CombatManager.Instance.CombatWon-=Conclude;
        _overlays.Clear();
    }
    private void MomentStarted(GodotObject track,string name)
    {
        if(name.EndsWith("quiet_loop"))return;
        var rate=Math.Min(SignatureMoves.Rate,2f);
        track.Call("set_time_scale",rate);
        track.Call("set_mix_duration",(AsterNames.Canonical(name)!.StartsWith("duet_mend")?.18f:name.EndsWith("stagger")?.022f:name.EndsWith("win")?.09f:.052f)/rate);
    }
    private void Enter(CombatState state)=>Duet.Try("arrival",()=>{
        if(_arrived||!IsActor()||!state.Creatures.Contains(_creature))return;
        _arrived=true;
        if(BeginReprise(state)||!Duet.Settings.EnablePrologue)return;
        if(Neutral())_animator.SetTrigger("DuetArrival");
        ShowMoment("arrival",true);
        ShowMoment("arrival_light");
    });
    internal void Conclude(CombatRoom room)=>Duet.Try("curtain",()=>{
        if(_won||!IsActor()||!room.CombatState.Players.Any(p=>p.Creature==_creature))return;
        _won=true;RetireMotifs();
        _curtain=(room.RoomType==RoomType.Boss,room.CombatState.Players.Count==1);
        // Instant mode may announce victory inside the very last AttackCommand.
        // Let the live blade reach that target before transitioning to the bow.
        // No room, command or delayed gameplay callback is kept.
        if(_burst is { } series && Current()==series.Expected && IsLive){
            Sprite.GetTree().CreateTimer(.6+.27*Outstanding,false).Timeout+=FinishStroke;
            ClosingTempo();
            return;
        }
        FinishStroke();
    });
    private (bool Boss,bool Solo)? _curtain;
    private void FinishStroke()=>Duet.Try("finish stroke",()=>{
        if(_curtain is not { } end)return;
        _curtain=null;
        if(!_won||!IsActor())return;
        ChangeBurst();
        if(FinishReprise(end.Boss,end.Solo)||!Duet.Settings.EnableCurtainCall)return;
        _animator.SetTrigger("DuetWin");
        var stage=ShowMoment("win",true,end.Boss?2:1);
        ShowMoment("win_light");
        if(end.Solo&&stage!=null&&Duet.Partner!=null&&Duet.Settings.EnableEmaEffects){
            var echo=Duet.Companion(stage,"together_loop",.136f,true,new Vector2(-164,1));
            stage.Call("reunion",echo);
        }
    });
    private bool Showable(Node2D? layer)=>layer!=null&&GodotObject.IsInstanceValid(layer)&&!layer.IsQueuedForDeletion()&&layer.IsInsideTree();
    private Node2D? ShowMoment(string name,bool behind=false,int size=1,bool small=false)
    {
        if(!Plan.AllowsMoment(name)||(name.StartsWith("rp_fall")?!Alive():!IsLive)||Duet.Script==null)return null;
        // One running instance per kind and actor. Consecutive hits refresh only
        // their own local flash. Never attach VFX as Spine mesh children.
        if(_overlays.TryGetValue(name,out var active)&&Showable(active)){
            active.Call("renew",size);
            return active;
        }
        var fx=Duet.NewLayer("HiroMoment_"+name);
        if(fx==null)return null;
        try{
            fx.SetMeta("hiro_moment",name);
            fx.Set("extra_sparks",Plan.EnableFlashes);
            fx.ZIndex=Sprite.ZIndex;fx.Position=Sprite.Position;
            fx.Call("configure",Sprite,name,Math.Min(SignatureMoves.Rate,2f),size,small,Duet.Settings.EnableEmaEffects,(int)VariantMode);
            fx.Call("intensity",Duet.Settings.EffectTier);
            var host=Sprite.GetParent();
            host.AddChild(fx);
            if(behind)host.MoveChild(fx,Sprite.GetIndex());
            _overlays[name]=fx;
            return fx;
        }catch{fx.QueueFree();throw;}
    }
    internal void BlockGain(int value,MegaCrit.Sts2.Core.Entities.Cards.CardPlay? cardPlay)
    {
        if(value<1||!Plan.EnableImpactAccents||!Duet.Settings.EnableGuardAndHurt||_won||!IsActor())return;
        if(cardPlay!=null&&!Plan.Allows(cardPlay.Card.Type))return;
        var shield=JustAddedShield();
        if(cardPlay!=null&&HasPaintedGuard(cardPlay)){
            // A real shield for this precise cast is already on screen.
            // Leave all unrelated block gains and the combat log intact.
            if(shield!=null)FadeShield(shield,.075f);
            return;
        }
        // A nearby active card already supplies its own large plate.
        var own=Current()?.Contains("skill_")==true||Current()?.Contains("power_")==true;
        if(ShowMoment("ward",false,value,own)!=null && shield!=null)FadeShield(shield,.09f);
    }
    internal void ImpactResult(Creature? dealer,DamageResult result)
    {
        if(_won||!Duet.Settings.EnableGuardAndHurt||!IsActor()||result.WasTargetKilled||result.TotalDamage<=0)return;
        bool broken=result.WasBlockBroken&&result.BlockedDamage>0;
        if(result.BlockedDamage>0)
        {
            if(_overlays.TryGetValue("ward",out var wall)&&Showable(wall))wall.QueueFree();
            ShowMoment(broken?"shatter":"parry",false,result.BlockedDamage);
            var pending=Current();
            bool reactive=Neutral()||pending?.EndsWith("parry",StringComparison.Ordinal)==true||
                (!_transforming && AsterNames.Canonical(pending) is ("hiro_skill_guard" or "hiro_step_skill_guard" or "hiro_late_skill_guard" or "duet_break_guard" or "duet_stagger" or "duet_guard_stagger" or "n1_hurt"));
            if(result.UnblockedDamage==0&&reactive)CatchSword(broken);
        }
        if(result.UnblockedDamage>0){
            // Self costs still have their own card choreography. Real external
            // hits use the native Hit branch, at the original gameplay timestamp.
            if(dealer==_creature)return;
            ShowMoment("hurt",false,result.UnblockedDamage,broken);
        }
    }
    internal void Dispelled()
    {
        if(_won||!Duet.Settings.EnableGuardAndHurt||!IsActor())return;
        ShowMoment("shatter");
        if(Neutral())_animator.SetTrigger("DuetBreak");
    }
    internal void Recovered(int amount)
    {
        if(amount<=0||!Duet.Settings.EnableHealingBloom||!IsActor()||_recallFrame==Engine.GetProcessFrames())return;
        if(Neutral())_animator.SetTrigger("DuetMend");
        if(ShowMoment("restore",false,amount,_won)!=null)_healingFrame=Engine.GetProcessFrames();
        if(!_won&&TimeReversal&&Duet.Settings.EnableEmaEffects&&Duet.Settings.SkillLight)
            ShowMoment("rewind",true);
        if(!_won)ShowMoment("restore_glow",true,amount);
    }
    internal bool HasShelter=>_overlays.TryGetValue("shelter",out var node)&&Showable(node);
    internal void TankBegan()
    {
        if(Duet.Settings.EnableEmaEffects&&IsActor()&&!_won)ShowMoment("shelter",true);
    }
    internal void EmbraceBlossom(){
        if(Duet.Settings.EnableEmaEffects&&IsActor()&&!_won)ShowMoment("embrace",false);
    }
}

[HarmonyPatch(typeof(CombatRoom),nameof(CombatRoom.OnCombatEnded))]
internal static class WinBeforeRewards
{
    // The game's win branch calls OnCombatEnded before Burning Blood and the
    // rewards. Defeat and abandon take another path. CombatWon is the fallback.
    static void Postfix(CombatRoom __instance)=>Duet.Try("win",()=>{
        foreach(var p in __instance.CombatState.Players)
            if(!p.Creature.IsDead&&PowerVisualSystem.Creatures.TryGetValue(p.Creature,out var actor))actor.Conclude(__instance);
    });
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.BlockGained))]
[HarmonyPriority(Priority.Last)]
internal static class MeetBlock
{
    static void Postfix(Creature receiver,int amount,MegaCrit.Sts2.Core.Entities.Cards.CardPlay? cardPlay){
        if(PowerVisualSystem.Creatures.TryGetValue(receiver,out var actor))Duet.Try("ward",()=>actor.BlockGain(amount,cardPlay));
    }
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.DamageReceived))]
internal static class MeetImpact
{
    static void Postfix(Creature receiver,Creature? dealer,DamageResult result){
        if(PowerVisualSystem.Creatures.TryGetValue(receiver,out var actor))Duet.Try("impact",()=>actor.ImpactResult(dealer,result));
    }
}

// CombatHistory omits hits once CombatManager.IsEnding is set. Observe only
// committed HP changes, never damage previews or dry runs.
[HarmonyPatch(typeof(Creature),nameof(Creature.LoseHpInternal))]
internal static class LastBossHit{
    // Public passes ValueProp, beta passes dryRun. A preview never changes
    // CurrentHp. Require the actual alive-to-dead transition in Postfix.
    static void Prefix(Creature __instance,out bool __state)=>
        __state=__instance.IsEnemy&&__instance.IsAlive;
    static void Postfix(Creature __instance,bool __state){
        if(!__state||__instance.IsAlive||__instance.CombatState is not {} state||state.Players.Count!=1)return;
        if(PowerVisualSystem.Creatures.TryGetValue(state.Players[0].Creature,out var hero))
            Duet.Try("boss mark",()=>hero.FinalMark(__instance));
    }
}
[HarmonyPatch(typeof(CreatureCmd),nameof(CreatureCmd.LoseBlock))]
internal static class ExplicitShieldRemoval
{
    static void Prefix(Creature target,out int __state)=>__state=target.Block;
    static void Postfix(Creature target,Creature? remover,int __state){
        if(remover!=null&&remover!=target&&__state>0&&target.Block==0&&PowerVisualSystem.Creatures.TryGetValue(target,out var actor))
            Duet.Try("dispel",actor.Dispelled);
    }
}

[HarmonyPatch(typeof(Creature),nameof(Creature.HealInternal))]
internal static class MeetHeal
{
    static void Prefix(Creature __instance,out int __state)=>__state=__instance.CurrentHp;
    static void Postfix(Creature __instance,int __state){
        int n=__instance.CurrentHp-__state;
        if(n>0&&PowerVisualSystem.Creatures.TryGetValue(__instance,out var actor))Duet.Try("heal",()=>actor.Recovered(n));
    }
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.CardPlayFinished))]
internal static class RewindEnd
{
    static void Postfix(MegaCrit.Sts2.Core.Entities.Cards.CardPlay cardPlay)
    {
        Duet.Try("unspent cast",()=>SignatureEffects.EndCost(cardPlay));
        if(cardPlay.Card is MegaCrit.Sts2.Core.Models.Cards.NotYet&&
           PowerVisualSystem.Creatures.TryGetValue(cardPlay.Player.Creature,out var actor))
            actor.TimeReversal=false;
    }
}

// Keep the numeric heal and every gameplay event intact. Dim the stock cross
// only if this exact call added one over a fresh replacement on the same actor.
[HarmonyPatch(typeof(VfxCmd),nameof(VfxCmd.PlayOnCreatureCenter))]
internal static class HealCross
{
    static void Prefix(string path,out int __state)
    {
        __state=-1;
        if(path!="vfx/vfx_cross_heal")return;
        try{__state=NCombatRoom.Instance?.CombatVfxContainer?.GetChildCount()??-1;}
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    static void Postfix(Creature target,int __state)
    {
        if(__state<0)return;
        try{
            if(!PowerVisualSystem.Creatures.TryGetValue(target,out var actor)||!actor.HealingVisible)return;
            var room=NCombatRoom.Instance;
            var host=room?.CombatVfxContainer;
            var hero=room?.GetCreatureNode(target);
            if(host==null||hero==null||host.GetChildCount()!=__state+1||
                host.GetChild(__state) is not Node2D cross||cross.SceneFilePath!="res://scenes/vfx/vfx_cross_heal.tscn"||
                cross.GlobalPosition.DistanceSquaredTo(hero.VfxSpawnPosition)>1)return;
            cross.Modulate=new Color(cross.Modulate,cross.Modulate.A*actor.HealingCrossAlpha);
        }catch(Exception e){SignatureEffects.Warn(e);}
    }
}
