using Godot;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Entities.Creatures;

namespace HiroIronclad;

internal sealed partial class PowerVisualContext
{
    // The native zero-health state reports Normal while combat clears
    // powers. Hold on to the actual costume until the actor can rise.
    private HiroVisualState? _fallenForm;
    private HiroVisualState ImpactForm => _fallenForm??(_demon||_transforming?HiroVisualState.WitchForm:
        _strength>0?HiroVisualState.Strengthened:HiroVisualState.Normal);
    private string? _rise;
    private ulong _riseFrame,_interruptFrame;
    private float _dropOffset,_riseOffset;
    private bool _interrupted;
    private bool SameHit=>_interrupted&&Engine.GetProcessFrames()-_interruptFrame<=3;
    private static bool Falling(string? clip)=>AsterNames.Canonical(clip) is "n1_fall" or "n1_yield" or "reprise_fall" or "die";
    private static bool Rising(string? clip)=>AsterNames.Canonical(clip) is "n1_pulse" or "n1_recall" or "n1_arise" or "reprise_recall";
    private string DropName=>Plan.EnableLastFlower?"reprise_fall":"n1_fall";
    private bool CanStand()=>_arrived&&!_won&&!_disposed&&_creature.CurrentHp>0&&
        (_fallenForm.HasValue||(_rise!=null&&Engine.GetProcessFrames()-_riseFrame<=3));

    internal void BindLastStand(CreatureAnimator player,PowerStateGraph graph)
    {
        foreach(var form in AsterNames.Forms){
            foreach(var name in new[]{"n1_fall","reprise_fall"})
                player.AddAnyState("Dead",new AnimState(AsterNames.Scene(name,form)),()=>TakeFall(form,name));
            player.AddAnyState("N1Yield",new AnimState(AsterNames.Scene("n1_yield",form)),()=>ImpactForm==form);
            player.AddAnyState("Relaxed",new AnimState(AsterNames.Scene("relaxed_loop",form),true),()=>ImpactForm==form);
            foreach(string name in new[]{"n1_pulse","n1_recall","n1_arise","reprise_recall"}){
                string id=AsterNames.Scene(name,form);
                var s=ThenIdle(id,graph);
                player.AddAnyState("Revive",s,()=>CanStand()&&(_rise??ChooseRise())==id);
                player.AddAnyState("N1Return",s,()=>_rise==id);
            }
        }
    }
    private string ChooseRise(){
        string? pose=Current(),key=AsterNames.Canonical(pose);
        float f=CurrentFrames();
        if(Rising(pose)&&!SameHit){
            _riseOffset=f;return pose!;
        }
        if(key=="die")key="n1_fall";
        if(SameHit&&!Falling(pose)){key=DropName;f=_dropOffset;}
        var target=key switch {
            "reprise_fall" when f>=66&&Plan.EnableRecall=>"reprise_recall",
            "reprise_fall" or "n1_fall" when f>=49=>"n1_arise",
            "n1_yield" or "n1_fall" or "reprise_fall" when f>=23=>"n1_recall",
            _=>"n1_pulse"
        };
        _riseOffset=RecoveryKeys.At(ImpactForm,key,target,f);
        return AsterNames.Scene(target,ImpactForm);
    }
    private void LastStandHp(int before,int after)
    {
        if(after<=0&&before>0&&!_won&&Alive()){
            _fallenForm??=ImpactForm;
            _rise=null;_riseOffset=0;
            var pose=Current();
            _interruptFrame=Engine.GetProcessFrames();
            _interrupted=Rising(pose);
            _dropOffset=_interrupted?RecoveryKeys.At(ImpactForm,AsterNames.Canonical(pose),DropName,CurrentFrames()):0;
            if(_interrupted&&_arrived){
                using var outgoing=_state.GetCurrent(0);
                outgoing?.SetTimeScale(.1f);
            }
            if(_arrived&&!Falling(pose)){
                ++_aimTicket;
                _aimOwner=null;_waitingForRecovery=false;ChangeBurst();
                var stamp=_interruptFrame;
                // The normal Dead trigger and synchronous rescue get first
                // choice. Only bend a knee for a delayed intermediate state.
                Callable.From(()=>Duet.Try("loss of balance",()=>{
                    if(stamp==_interruptFrame&&_fallenForm.HasValue&&!_disposed&&!_stopped&&!_won&&Alive()&&
                       _creature.CurrentHp<=0&&!Falling(Current())&&_dropOffset<46)
                        _animator.SetTrigger("N1Yield");
                })).CallDeferred();
            }
            return;
        }
        if(_fallenForm.HasValue&&after>0&&before<=0)return;
        Refresh(null);
    }
    private void LastStandRevived(Creature actor)
    {
        bool ready=_arrived&&!_won&&Alive();
        if(ready){_rise=ChooseRise();_riseFrame=Engine.GetProcessFrames();_recallFrame=_riseFrame;}
        _stopped=false;_transforming=false;
        Changed(false);
        if(ready){
            var stamp=_riseFrame;
            // Handle the native Revive on either side of this callback.
            // A synchronous rescue may arrive before Dead is ever issued.
            Callable.From(()=>Duet.Try("stand",()=>{
                if(stamp==_riseFrame&&ReadyForN1&&!Rising(Current())&&
                   (Falling(Current())||PowerStateGraph.IsIdle(Current())||AsterNames.Canonical(Current()) is "n1_hurt" or "duet_stagger"))
                     _animator.SetTrigger("N1Return");
            })).CallDeferred();
        }else _animator.SetTrigger("Idle");
        Duet.Try("recall",Recalled);
        _fallenForm=null;
        // Changed(false) deliberately runs under the fallen guard to keep
        // the rescue pose. Now rebuild only powers the game actually kept.
        if(ready)Duet.Try("recall ornaments",()=>{
            RefreshMotifs();
            if(ValidLayer(_keptLight))
                _keptLight!.Call("keep_after_recall",1.17f/Math.Min(SignatureMoves.Rate,2f));
        });
    }
    private void LastStandStarted(GodotObject track,string? clip,string? previous)
    {
        string? action=AsterNames.Canonical(clip);
        bool tired=previous?.Contains("health",StringComparison.Ordinal)==true;
        if(Falling(clip)){
            _fallenForm??=ImpactForm;
            _rise=null;
            ++_aimTicket;
            float f=SameHit?_dropOffset:0;
            if(action!="n1_yield"&&AsterNames.Canonical(previous)=="n1_yield")f=_yieldAt;
            float speed=action=="n1_yield"?1:Math.Min(SignatureMoves.Rate,2f);
            if(f>0)track.Call("set_track_time",f/60f);
            track.Call("set_time_scale",speed);
            track.Call("set_mix_duration",(SameHit?.112f:tired?.105f:f>0?.047f:.066f)/speed);
            if(action=="reprise_fall")Duet.Try("last flower",ShowLastFlower);
            else if(action!="n1_yield")StopGestures();
        }else if(Rising(clip)){
            float speed=Math.Min(SignatureMoves.Rate,2f);
            if(_riseOffset>0)track.Call("set_track_time",_riseOffset/60f);
            track.Call("set_time_scale",speed);
            track.Call("set_mix_duration",(SameHit?.107f:previous==clip?0f:action=="reprise_recall"?.046f:tired?.086f:action=="n1_pulse"?.055f:.081f)/speed);
        }
    }
    private float _yieldAt;
    private bool TakeFall(HiroVisualState form,string name){
        if(ImpactForm!=form||DropName!=name)return false;
        _yieldAt=AsterNames.Canonical(Current())=="n1_yield"?Math.Clamp(CurrentFrames(),0,41):0;
        return true;
    }
}
