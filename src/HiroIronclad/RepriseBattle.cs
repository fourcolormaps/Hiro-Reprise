using Godot;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Rooms;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace HiroIronclad;
internal sealed partial class PowerVisualContext
{
    private bool _lostHp, _boss, _solo, _opened;
    private int _act, _gesture;
    private ulong? _recallFrame;
    private string _runSeed="";
    private SceneTreeTimer? _pause;
    private static PowerVisualSettings Plan=>Duet.Settings;
    private static string Stem(HiroVisualState m)=>m==HiroVisualState.Normal?"":m==HiroVisualState.Strengthened?"strength_":"witch_";
    internal void BindReprise(CreatureAnimator player,PowerStateGraph graph)
    {
        AnimState Action(string name,bool victory=false,string loop="") {
            var branch=new AnimState(name);
            if(victory)branch.AddNextState(new AnimState(loop,true));
            else foreach(var (idle,condition) in graph.Idles)branch.AddNextState(idle,condition);
            return branch;
        }
        foreach(var form in new[]{HiroVisualState.Normal,HiroVisualState.Strengthened,HiroVisualState.WitchForm})
        {
            string prefix="reprise_"+Stem(form);
            foreach(string name in new[]{"gate1","gate2","gate3","listen","ribbon","exhale","vigil","smile","triumph"}){
                if(!_controller.HasAnimation(prefix+name))continue;
                bool end=name is "smile" or "triumph";
                player.AddAnyState("Reprise_"+name,Action(prefix+name,end,prefix+"still_loop"),()=>VariantMode==form&&!_stopped&&(_won==end));
            }
        }
    }
    private void NoticeLoss(int oldValue,int value)
    {
        if(_arrived&&!_won&&oldValue>value){
            _lostHp=true;
            _hurtStamp=Engine.GetProcessFrames();
            _lastLoss=oldValue-value;
        }
    }
    private bool InGesture(){
        var now=Current();
        return now!=null&&now.StartsWith("reprise_")&&
            (now.EndsWith("_listen")||now.EndsWith("_ribbon")||now.EndsWith("_exhale")||now.EndsWith("_vigil"));
    }
    private void HideMoment(string key){
        if(_overlays.Remove(key,out var current)&&Showable(current))current.QueueFree();
    }
    private void EndReprise()
    {
        StopGestures();
        Duet.Try("score exit",()=>Edition.EndMusic(Sprite));
    }
    private void StopGestures(){
        if(_pause!=null&&GodotObject.IsInstanceValid(_pause))_pause.Timeout-=NextGesture;
        _pause=null;
    }
    private void Rest(float seconds){
        StopGestures();
        if(!Plan.EnableIdleGestures||_disposed||_won||!_arrived||!Alive()||!Sprite.IsInsideTree())return;
        _pause=Sprite.GetTree().CreateTimer(seconds,false);
        _pause.Timeout+=NextGesture;
    }
    private void NextGesture()=>Duet.Try("idle",()=>{
        StopGestures();
        if(_disposed||_won||!_arrived||!Alive()||_stopped)return;
        if(!Plan.EnableIdleGestures)return;
        var cm=CombatManager.Instance;
        if(!IsActor()||cm.IsPaused||cm.PlayerActionsDisabled||!cm.IsInProgress||cm.IsEnemyTurnStarted||
           _transforming||!PowerStateGraph.IsIdle(Current())||_creature.GetHpPercentRemaining()<=.30||
           _creature.Player==null||cm.IsExecutingCardOrPotionEffect(_creature.Player)){
            Rest(3.9f);return;
        }
        _gesture=(_gesture+Duet.StageRandom.Next(1,3))%3;
        string choice=_demon&&_gesture==2&&Plan.EnableWitchRegalia?"vigil":new[]{"listen","ribbon","exhale"}[_gesture];
        _animator.SetTrigger("Reprise_"+choice);
        Rest(9+Duet.StageRandom.NextSingle()*9f);
    });
    private bool BeginReprise(CombatState state){
        _solo=state.Players.Count==1;
        _act=Duet.Chapter(state.RunState);
        _boss=state.Encounter?.RoomType==RoomType.Boss;
        _runSeed=state.RunState.Rng.StringSeed;
        _opened=true;
        if(Plan.EnableIdleGestures)_gesture=Duet.StageRandom.Next(3);
        Duet.Try("wardrobe",Wardrobe);
        if(Plan.EnableIdleGestures)Duet.Try("idle timer",()=>Rest(7f+Duet.StageRandom.NextSingle()*6f));
        if(_boss&&Plan.EnableBossEntrance&&Plan.EnablePrologue&&Neutral()){
            _animator.SetTrigger("Reprise_gate"+_act);
            ShowMoment("rp_gate",true,_act);
            ShowMoment("rp_bell",false,_act);
            return true;
        }
        return false;
    }
    private void ShowLastFlower()
    {
        ReleaseLight();
        // Deliberately keep the game's death timer unmodified.
        foreach(var name in new[]{"rp_bastion","rp_aura","rp_gaze","rp_rewind","rp_reach","rp_catch","ward","restore","restore_glow","shelter"})HideMoment(name);
        StopGestures();
        var flower=ShowMoment("rp_fall");
        flower?.Call("n1_last_stand");
        ShowMoment("rp_fall_shadow",true);
    }
    private void RepriseStarted(GodotObject track,string clip)
    {
        if(Falling(clip)||Rising(clip))return;
        if(clip.EndsWith("_still_loop"))return;
        float speed=InGesture()?1:Math.Min(SignatureMoves.Rate,2f);
        track.Call("set_time_scale",speed);
        track.Call("set_mix_duration",(InGesture()?.13f:.06f)/speed);
        if(clip.EndsWith("_ribbon")||clip.EndsWith("_listen")||clip.EndsWith("_vigil"))
            ShowMoment("rp_gesture",false,clip.EndsWith("_vigil")?3:clip.EndsWith("_ribbon")?2:1);
    }
    private void Recalled(){
        if(!_arrived||_won||_disposed||!IsActor()||_creature.IsDead||_creature.CurrentHp<=0)return;
        _lostHp=true;
        if(_solo&&Plan.EnableHomecoming&&Plan.EnablePromiseEnding)Edition.Remember(_runSeed);
        HideMoment("rp_fall");HideMoment("rp_fall_shadow");
        Rest(9f);
        if(!Plan.EnableRecall)return;
        _recallFrame=Engine.GetProcessFrames();
        foreach(var key in new[]{"rp_rewind","rp_reach","rp_catch","hurt","shatter","restore","restore_glow"})HideMoment(key);
        ShowMoment("rp_rewind",true);
        var stage=ShowMoment("rp_reach",true);
        var spark=ShowMoment("rp_catch");
        if(_riseFrame==Engine.GetProcessFrames()&&_rise!=null)spark?.Call("n1_last_stand");
        if(stage!=null&&_solo&&Plan.EnableEmaEffects&&Duet.Partner!=null)
        {
            var partner=Duet.Companion(stage,"catch",.164f,false,new Vector2(-208,3));
            partner.Call("set_time_scale",Math.Min(SignatureMoves.Rate,2f));
            stage.Call("reunion",partner);
            spark?.Call("find_hands",partner);
        }
        GD.Print("[Reprise] Recall seen on a living actor.");
    }
    // Read the actual hit centre before the target is removed. The animated
    // accent is attached to the hero's independent effects layer.
    private Vector2? _lastCut;
    internal void FinalMark(Creature victim)
    {
        if(!_boss||_won||!_solo||!Plan.EnableBossFinish||!Plan.EnableCurtainCall||!victim.IsPrimaryEnemy||
            _creature.CombatState is not {} state||state.Enemies.Any(x=>x!=victim&&x.IsAlive&&x.IsPrimaryEnemy))return;
        if(NCombatRoom.Instance?.GetCreatureNodeIncludingDying(victim) is not {} foe||!foe.IsInsideTree())return;
        _lastCut=foe.Hitbox.GetGlobalRect().GetCenter();
        if(ShowMoment("rp_final") is {} line){
            line.ZIndex=Sprite.ZIndex+4;
            line.Call("goal",line.ToLocal(_lastCut.Value));
            GD.Print("[Reprise] Final stroke at "+_lastCut.Value);
        }
    }
    private bool FinishReprise(bool boss,bool solo){
        StopGestures();HideMoment("rp_bastion");
        Duet.Try("coda",()=>Edition.EndMusic(Sprite));
        bool finish=Plan.EnableBossFinish&&boss;
        bool perfect=_arrived&&!_lostHp&&Plan.EnablePerfectVictory;
        if(!Plan.EnableCurtainCall||(!perfect&&!finish))return false;
        _animator.SetTrigger(finish?"Reprise_triumph":"Reprise_smile");
        ShowMoment("rp_win",false,finish?2:1,perfect);
        var stage=ShowMoment("rp_garden",true,finish?2:1,perfect);
        if(stage!=null&&Duet.Partner!=null&&Plan.EnableEmaEffects&&solo){
            var partner=Duet.Companion(stage,perfect?"rush":"together_loop",.134f,!perfect,new Vector2(-160,1));
            partner.Call("set_time_scale",Math.Min(SignatureMoves.Rate,2f));
            stage.Call("reunion",partner);
        }
        GD.Print($"[Reprise] Victory • perfect={perfect} boss={finish}");
        return true;
    }
    private void Wardrobe(){
        if(!_arrived||!_opened||!Alive()||_disposed)return;
        bool present=!_won&&!_stopped&&!_creature.IsDead;
        bool witch=_demon&&present&&Plan.EnableAmbientEffects&&Plan.EnableWitchRegalia;
        void Retain(string key,bool on,bool behind) {
            if(!on){HideMoment(key);return;}
            if(_overlays.TryGetValue(key,out var n)&&Showable(n))return;
            ShowMoment(key,behind,_act);
        }
        Retain("rp_aura",witch,true);
        Retain("rp_gaze",witch,false);
        Retain("rp_bastion",present&&Plan.Wards&&PowerMoves.Effects&&_creature.GetPowerAmount<BarricadePower>()>0,true);
        RefreshMotifs();
        if(_overlays.TryGetValue("rp_bastion",out var panel)&&Showable(panel))panel.Call("fortify",_creature.Block);
        if(_solo){
            if(present)Edition.Music(Sprite,_boss,_demon);
            else Edition.EndMusic(Sprite);
        }
    }
    private void BlockUpdated(int oldBlock,int newBlock)=>Duet.Try("wall",()=>{
        if(newBlock==0&&oldBlock>0)_guardLostOn=Engine.GetProcessFrames();
        if(_overlays.TryGetValue("rp_bastion",out var layer)&&Showable(layer))layer.Call("fortify",newBlock);
    });
}
