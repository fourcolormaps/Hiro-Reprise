using Godot;
using MegaCrit.Sts2.Core.Animation;
namespace HiroIronclad;

// A defence can resolve only two frames after a multi-hit attack. Prepare
// its paint from the live hand, but don't let the cast swallow the attack.
// No CardPlay, command, Creature or callback is stored on this score.
internal sealed partial class AsterBurst
{
    internal bool Cast;
    internal bool Revealed;
    internal bool IsCrown=>AsterNames.IsCrown(Expected);
    private sealed record Layer(Node2D Ink,string Id,string Form,string Role,Rect2 Box,int Amount,int Beat);
    private readonly List<Layer> _layers=[];
    internal void Hold(Node2D ink,string id,string form,string role,Rect2 box,int amount,int beat)
    {
        ink.Hide();
        ink.ProcessMode=Node.ProcessModeEnum.Disabled;
        ink.AddToGroup("hiro_pending_beats");
        _layers.Add(new(ink,id,form,role,box,amount,beat));
    }
    internal void ShowCast(PowerVisualContext actor)
    {
        foreach(var v in _layers){
            var fx=v.Ink;
            if(!Valid(fx))continue;
            try{
                if(!actor.IsLive||!PowerVisualSystem.Settings.AllowsInk(v.Role)||!fx.IsInsideTree()){
                    fx.QueueFree();continue;
                }
                fx.RemoveFromGroup("hiro_pending_beats");
                actor.FrameLight(fx,v.Id,v.Form,v.Role,null,v.Box,v.Amount,v.Beat);
                fx.ProcessMode=Node.ProcessModeEnum.Inherit;
                fx.Show();
                fx.QueueRedraw();
            }catch(Exception e){
                if(Valid(fx))fx.QueueFree();
                SignatureEffects.Warn(e);
            }
        }
        _layers.Clear();
    }
}

internal sealed partial class PowerVisualContext
{
    private AsterBurst? _composing;
    // The animator tests its local transitions in insertion order. Add
    // no handler to the global game input or the command queue. These
    // actions are only eligible while our own actor has strokes outstanding.
    internal void BindInterleave(CreatureAnimator anim,PowerStateGraph graph)
    {
        var all=AsterCuts.Blows.Keys.Concat(AsterCuts.Casts.Keys)
            .Concat(AsterNames.Forms.Select(f=>SignatureMoves.Clip("n1_instant_pair",f)))
            .Concat(new[]{"a3_crown_swift","a3_crown_swift_iron"});
        foreach(var clip in all){
            var state=ThenIdle(clip,graph);
            anim.AddAnyState("Cast",state,()=>_burst!=null&&CarryCast(false,clip));
            anim.AddAnyState("PowerUp",state,()=>_burst!=null&&CarryCast(true,clip));
            if(!Casting(clip)&&!AsterNames.IsCrown(clip))continue;
            // A later Attack can hand the track to a previously owed cast.
            foreach(string trigger in new[]{"Attack","heavyAttack","Cast"})
                anim.AddAnyState(trigger,state,()=>_burst!=null&&TakeSignature(trigger,clip));
        }
    }
    private string? NextOnTrack(AsterBurst front)
    {
        if(_clipContacts==0)return front.Expected;
        if(Twin(front.Expected)&&_clipContacts==1&&front.Remaining>0)
            return SignatureMoves.Clip("pair_return",front.Form);
        if(front.Tail.TryPeek(out var next))return next;
        return _following.TryPeek(out var group)?group.Expected:null;
    }
    private bool CarryCast(bool power,string clip)
    {
        if(_openPlays.Count==0||_burst is not { } front||_pending!=null||_won||_stopped||
           (_transforming&&!front.IsCrown)||_rate<=2||_composing!=null)return false;
        var p=_openPlays[^1];
        if(p.Claimed||PowerEnqueue.Early==this||NextOnTrack(front)!=clip)return false;
        // Stomp asks for a separate lift before the real Attack, both
        // on this frame. Let that trigger continue the previous stroke.
        // Only the native attacker factory can enqueue the actual Stomp.
        if(!power&&p.StompReady&&IsLive&&BladeBusy&&Current()==front.Expected&&
           SignatureMoves.Rate>2&&CanFollow(front.Form,VariantMode)){
            p.StompReady=false;
            _stompOffset=0;
            return ResumeBlade(front)==clip;
        }
        if(p.Beat is not CastBeat beat)return false;
        bool ability=beat.Phase.StartsWith("power_",StringComparison.Ordinal);
        if(ability!=power&&!(ability&&!power&&beat.Phase=="power_plain"))return false;
        try{
            if(!IsLive||!BladeBusy||Current()!=front.Expected||SignatureMoves.Rate<=2||
               !CanFollow(front.Form,VariantMode))return false;
            string id=SignatureMoves.Clip(beat.Phase,Mode);
            if(!AsterCuts.Casts.ContainsKey(id)||!_animator.HasTrigger(id))return false;
            var packet=new AsterBurst(new object(),Engine.GetProcessFrames(),VariantMode){Count=1,Cast=true,Lift=0};
            _carryBlade=0;
            if(ContinueBlade(packet,id)!=clip){ChangeBurst();return false;}
            p.Claimed=true;
            if(PowerVisualSystem.Settings.Allows(p.Play.Card.Type)){
                _composing=packet;
                try{
                    if(beat.Phase is "step_skill_guard" or "late_skill_guard")beat=beat with {Phase="skill_guard"};
                    p.Visual=SignatureEffects.LitCast(this,beat,p.Play,_rate,ability);
                    if(ValidLayer(p.Visual)&&p.Early!=null)Recede(p.Early,p.Alpha);
                }catch(Exception ex){SignatureEffects.Warn(ex);}
                finally{_composing=null;}
            }
            return true;
        }
        catch(Exception ex){SignatureEffects.Warn(ex);ChangeBurst();return false;}
    }
    private bool CanFollow(HiroVisualState old,HiroVisualState current)
        =>old==current||old==HiroVisualState.Normal&&current==HiroVisualState.Strengthened||
          current==HiroVisualState.WitchForm&&_demon&&(_burst?.IsCrown==true||CrownQueued);
}
