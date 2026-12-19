using Godot;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Models;
namespace HiroIronclad;

// A same-tick command owns its own visual continuation. It never schedules
// combat actions. Reactions, casts and form changes take priority.
internal sealed partial class AsterBurst
{
    internal readonly Queue<string> Tail=new();
    internal string? Expected;
    internal float? Lift;
}

internal sealed partial class PowerVisualContext
{
    private int _aimTicket;
    private CardModel? _aimOwner;
    private string? _castKey;
    private float _castOffset,_castDelay;
    private static bool Casting(string? name)=>name!=null&&AsterCuts.Casts.ContainsKey(name);
    // Capture before the live state changes. Reading the track in OnStarted
    // gets the incoming cast at zero, losing the pose of the held card.
    private void CaptureLift(string clip,CastBeat beat)
    {
        _castKey=clip;
        _castOffset=(Casting(clip)&&_pose.Key==beat.Phase)?Prepared():0;
        _castDelay=beat.Cue;
    }
    private void AsterCastContact()
    {
        if(_rate>2&&_burst is {Cast:true} cast&&cast.Expected==Current()){
            ++_clipContacts;
            cast.Cross(this);
            return;
        }
        if(!_accelerated||!Casting(Current()))return;
        _accelerated=false;
        using var entry=_state.GetCurrent(0);
        entry?.SetTimeScale(_rate);
    }
    private AsterWindup _pose=AsterCuts.Plain;
    private float _attackDelay=.15f;
    private float _drawBlend;
    // A four-frame tap can replace a seven-frame draw before it has taken
    // over from an extended sword. Carry the unfinished blend through the
    // handoff. Never extend the combat wait or retime the impact.
    private float CarryBlend(float frame)=>_drawBlend>4
        ? Math.Clamp((_drawBlend-frame)*1.75f,0,6.75f) : 0;
    private bool _followThrough;
    private bool _waitingForRecovery, _accelerated;
    private float _cancelOffset, _cancelMix, _releaseOffset, _interruptMix;
    private ulong? _doubleTick;
    private float _firstFrame;
    private AsterBurst? _burst;
    private string? _lastMainClip;
    private bool ReadyForN1=>!_won&&!_stopped&&!_transforming&&IsActor();
    private static bool Cutting(string? key)=>AsterNames.Canonical(key)=="hiro_n1_instant_pair" || key!=null&&AsterCuts.Blows.ContainsKey(key);
    private static bool Shield(string? key)=>AsterNames.Canonical(key) is "hiro_skill_guard" or "hiro_step_skill_guard" or "hiro_late_skill_guard" or "duet_parry" or "duet_break_guard";
    private static float Contact(string? key)=>key!=null&&AsterCuts.Blows.TryGetValue(key,out var c)?c.Hit:23;
    private float CurrentFrames(){
        using var track=_state.GetCurrent(0);
        return track==null?0:60f*track.BoundObject.Call("get_track_time").AsSingle();
    }
    private float Prepared(){
        var now=Current();
        if(now==_pose.Wait)return _pose.Frames;
        if(now==_pose.Draw)return Math.Clamp(CurrentFrames(),0,_pose.Frames);
        return 0;
    }
    private static AnimState ThenIdle(string key,PowerStateGraph graph){
        var a=new AnimState(key);
        foreach(var (idle,ok) in graph.Idles)a.AddNextState(idle,ok);
        return a;
    }
    internal void BindAsterImpact(CreatureAnimator anim,PowerStateGraph graph)
    {
        bool Braced(HiroVisualState form,string source){
            if(VariantMode!=form||!ReadyForN1||!Duet.Settings.EnableGuardAndHurt||AsterNames.Canonical(Current())!=source)return false;
            float d=CurrentFrames()-Contact(Current());
            if(d < -5 || d>14)return false;
            _interruptMix=Math.Abs(d)<.15f?0:Math.Clamp(Math.Abs(d)*.85f,2.7f,8);
            return true;
        }
        foreach(var form in AsterNames.Forms)
        foreach(var (src,suffix) in new[]{("attack",""),("attack_heavy","_heavy"),("hiro_ash","_ash")})
            anim.AddAnyState("Hit",ThenIdle(AsterNames.Prefix(form)+"aster_stagger"+suffix,graph),()=>Braced(form,src));
    }
    private ulong? _settledBash;
    private string? AfterBash(){
        string? now=Current();
        if(_pose.Key is "step_skill_guard" or "late_skill_guard" && (now==_pose.Wait||now==_pose.Draw))return _pose.Key;
        if(AsterNames.Canonical(now)=="hiro_bash")
            return CurrentFrames()<=52.25f?"step_skill_guard":"late_skill_guard";
        if(_settledBash is ulong time&&Time.GetTicksMsec()-time<=650&&PowerStateGraph.IsIdle(now))return "late_skill_guard";
        return null;
    }
    private float _stompOffset;
    private bool WindUpStomp(HiroVisualState form){
        if(!ReadyForN1||VariantMode!=form||_openPlays.Count==0||!_openPlays[^1].StompReady)return false;
        _openPlays[^1].StompReady=false;
        _pose=AsterCuts.Pick("weighty",form);
        _stompOffset=Prepared();
        return true;
    }
    internal void BindN1(CreatureAnimator anim,PowerStateGraph graph)
    {
        foreach(var pose in AsterCuts.All){
            var draw=new AnimState(pose.Draw);
            draw.AddNextState(new AnimState(pose.Wait,true));
            anim.AddAnyState(pose.Draw,draw);
            anim.AddAnyState(pose.Ease,ThenIdle(pose.Ease,graph));
        }
        foreach(var id in AsterNames.Bridges) anim.AddAnyState(id,ThenIdle(id,graph));
        foreach(var form in AsterNames.Forms){
            var prep=AsterCuts.Pick("weighty",form);
            var stomp=new AnimState(prep.Draw);
            stomp.AddNextState(new AnimState(prep.Wait,true));
            anim.AddAnyState("Cast",stomp,()=>WindUpStomp(form));
            // The card builder occasionally emits Attack for heavy cards.
            // Retain the same signal, while selecting the prepared template.
            foreach(string name in new[]{"attack","attack_heavy"}){
                var id=AsterNames.Prefix(form)+name;
                // Private continuation for successive instant template strikes.
                anim.AddAnyState("a3_repeat_"+id,ThenIdle(id,graph));
                foreach(string trigger in new[]{"Attack","heavyAttack","Cast"})
                    anim.AddAnyState(trigger,ThenIdle(id,graph),()=>(VariantMode==form||_burst?.Expected==id)&&TakeSignature(trigger,id));
            }
        }
    }
    private ulong? _guardLostOn;
    private bool GuardStillRaised()=>Shield(Current())&&CurrentFrames() is >=12 and <65||
        _guardLostOn is ulong recent&&Engine.GetProcessFrames()-recent<=1;
    private void CatchSword(bool broken)=>_animator.SetTrigger(broken?"DuetBreak":"DuetParry");
    internal int N1SelectCard(CardModel card)
    {
        if(!ReadyForN1)return 0;
        string? action=Current();
        if(!PowerStateGraph.IsIdle(action) && !Shield(action) && !InGesture() && !Cutting(action)
           && !AsterCuts.Posing(action) && !Casting(action) && !AsterNames.IsBridge(action) && AsterNames.Canonical(action) is not ("duet_arrival" or "n1_cast"))return 0;
        var token=++_aimTicket;
        var old=_pose;
        _aimOwner=card;
        string? key=SkillMoves.Chosen(card,out var chosen)?chosen.Phase:SignatureMoves.Resolve(card);
        if(key=="skill_guard"&&AfterBash() is string bridge)key=bridge;
        _pose=AsterCuts.Pick(key,VariantMode);
        _waitingForRecovery=BladeBusy || Cutting(action)&&CurrentFrames()<Contact(action)+5 ||
            action!=null&&AsterCuts.Casts.TryGetValue(action,out var cast)&&CurrentFrames()<cast.Hit+2;
        if(!_waitingForRecovery && (old!=_pose || action!=_pose.Wait && action!=_pose.Draw))_animator.SetTrigger(_pose.Draw);
        return token;
    }
    private void LiftAfterRecovery()
    {
        if(_followThrough){
            _followThrough=false;
            using var live=_state.GetCurrent(0);
            live?.SetTimeScale(_rate);
        }
        if(_burst is { } group){
            // Same form, still live, no interruption. A hover by itself
            // must not erase the last hits. Handle that draw after the tail.
            if(_rate>2&&(!_won||_curtain.HasValue)&&IsActor()&&!_transforming&&
               PowerVisualSystem.Settings.EnableSignatureMoves&&
               Current()==group.Expected&&_clipContacts>0&&StepBlade() is string next&&
               (Twin(next)||AsterCuts.Blows.ContainsKey(next)||Casting(next)||AsterNames.IsCrown(next))){
                var key=AsterCuts.Blows.GetValueOrDefault(next).Key;
                var trigger=key is "swift" or "weighty"?"a3_repeat_"+next:next;
                if(_animator.HasTrigger(trigger)){
                    bool held=_waitingForRecovery;
                    var owner=_aimOwner;
                    int ticket=_aimTicket;
                    _animator.SetTrigger(trigger);
                    if(held){_waitingForRecovery=true;_aimOwner=owner;_aimTicket=ticket;}
                    return;
                }
            }
            ChangeBurst();
        }
        if(_curtain.HasValue){FinishStroke();return;}
        if(!_waitingForRecovery){FinishInNewForm();return;}
        _waitingForRecovery=false;
        _pose=AsterCuts.Pick(_pose.Key,VariantMode);
        if(ReadyForN1)_animator.SetTrigger(_pose.Draw);
    }
    internal void N1Released(int ticket,bool confirmed)
    {
        if(ticket!=_aimTicket||_disposed)return;
        void Withdraw()=>Duet.Try("03B withdraw",()=>{
            if(ticket!=_aimTicket||!ReadyForN1)return;
            // Burning Pact may wait at an open hand selection for several
            // seconds before the native trigger. Only protect this CardPlay.
            if(confirmed&&_openPlays.Any(p=>!p.Claimed&&p.Beat is CastBeat beat&&beat.Phase==_pose.Key&&ReferenceEquals(p.Play.Card,_aimOwner)))return;
            _aimOwner=null;
            _waitingForRecovery=false;
            if(Current()!=_pose.Draw&&Current()!=_pose.Wait)return;
            float length=_pose.Frames;
            float n=Prepared(),left=length-n;
            // Match a partial lift to the corresponding point on its own
            // curved withdrawal. Do not visit the held guard on a short tap.
            if(n<3.5f){_cancelOffset=Math.Max(0,left-Math.Min(n,2.8f));_cancelMix=4.6f;}
            else{
                var lead=Math.Min(left,Math.Max(.45f,.78f*(n-4.1f)));
                var ramp=3.6f+.36f*Math.Abs(n-length*.48f)+lead*.35f;
                var braking=1.12f*left-.84f+.32f*MathF.Pow(Math.Max(0,length-3-n),2);
                _cancelMix=Math.Clamp(Math.Min(ramp,braking),1.17f,5.45f);
                _cancelOffset=Math.Max(0,left-Math.Min(_cancelMix,lead));
                using var outgoing=_state.GetCurrent(0);
                outgoing?.SetTimeScale(0);
            }
            if(Current()==_pose.Draw)_cancelMix=Math.Max(_cancelMix,CarryBlend(n));
            _animator.SetTrigger(_pose.Ease);
        });
        if(!confirmed){Withdraw();return;}
        if(Alive()&&Sprite.IsInsideTree())Sprite.GetTree().CreateTimer(1.4,false).Timeout+=Withdraw;
    }
    private string N1Choose(string requested,float speed,AsterBurst? burst)
    {
        _carryBlade=0;
        if(burst==null)ChangeBurst();
        var beat=AsterNames.Canonical(requested);
        bool match=AsterCuts.Blows.TryGetValue(requested,out var attack) && !attack.Return && _pose.Key==attack.Key;
        float frame=match?Prepared():0;
        if(burst!=null){
            burst.Lift??=frame;
            frame=burst.Lift.Value;
        }
        if(beat=="hiro_pair"){_doubleTick=Engine.GetProcessFrames();_firstFrame=frame;}
        if(beat=="hiro_pair_return"&&_doubleTick==Engine.GetProcessFrames()&&speed>2)
            requested=SignatureMoves.Clip("n1_instant_pair",VariantMode);
        _releaseOffset=frame;
        return burst==null?requested:ContinueBlade(burst,requested);
    }
    // No-draw attacks can be asked to land in nine 60 Hz frames. Running
    // 31 authored frames at a constant 3.1x skips the entire descending arc.
    // Blend from the displayed pose into the later preparation instead. This
    // keeps the command's original contact, events and post-hit speed intact.
    // The values below are measured in tools/profile-tap.mjs over all rigs.
    private void EaseShortWindup(string key,ref float start,ref float blend)
    {
        if(_rate>2)return;
        (float held,float entry,float mix)=key switch {
            "weighty" => (18f,23.5f,5.5f),
            "swift" => (10f,9.5f,3.3f),
            "ash" => (14f,11.5f,3.15f),
            "howl" => (18f,19f,3.5f),
            _ => (0f,0f,0f)
        };
        if(held<=0||start>=held-.05f)return;
        float progress=Math.Clamp(start/held,0f,1f);
        // With a longer native windup the full arc already fits. Keep more
        // of it unless a short tap comes in from a fully unprepared stance.
        float spare=Math.Clamp((_attackDelay-.15f)*60f,0f,7f);
        entry=Math.Max(0,entry-spare*.84f);
        float mapped=entry+(held-entry)*progress;
        start=Math.Max(start,mapped);
        blend=Math.Max(blend,mix+(1.9f-mix)*progress);
    }
    private void AlignImpact(GodotObject track,float frames,float? castWait=null)
    {
        // Match the existing combat wait by adjusting only the approach.
        // The impact event restores the normal card speed for recovery.
        if(_rate>2||frames<=0)return;
        float tick=(float)Sprite.GetProcessDeltaTime()*60*_rate;
        float requested=Math.Max(.001f,castWait??_attackDelay)*60;
        float window=tick>.1f&&tick<=4.01f?(MathF.Floor(requested/tick+.0001f)+1)*tick:requested+Math.Clamp(tick,.25f,1f);
        float factor=frames/window;
        _accelerated=Math.Abs(factor-1)>.00001f;
        if(_accelerated)track.Call("set_time_scale",_rate*factor);
    }
    private void N1Contact(){
        var key=Current();
        if(key==null||!Cutting(key))return;
        if(_rate>2){
            if(_burst is { } instant&&key==instant.Expected){++_clipContacts;instant.Cross(this);}
            return;
        }
        _followThrough=AsterCuts.Blows.TryGetValue(key,out var beat)&&beat.Chain;
        if(!_accelerated&&!_followThrough)return;
        _accelerated=false;
        using var entry=_state.GetCurrent(0);
        float tick=(float)Sprite.GetProcessDeltaTime()*60*_rate;
        // Between two native events a normal hit has a 0.2 s follow-through.
        // Stretch only this interval, with no event or timer on the command.
        float span=tick>.1f&&tick<=4.01f?(MathF.Floor(12/tick+.0001f)+1)*tick:13;
        entry?.SetTimeScale(_followThrough?_rate*(beat.Handoff-beat.Hit)/span:_rate);
    }
    private void N1Started(GodotObject track,string? clip)
    {
        _clipContacts=0;
        if(_burst!=null&&clip!=_burst.Expected){
            // An unrelated reaction can still interrupt this actor. If a
            // granted crown was waiting, never strand the previous skin.
            bool awarded=_demon&&CrownQueued;
            ChangeBurst();
            if(awarded){
                _crownReveal=false;
                ApplyAppearance();
            }
        }
        string? before=_lastMainClip;
        _lastMainClip=clip;
        _settledBash=PowerStateGraph.IsIdle(clip)&&AsterNames.Canonical(before)=="hiro_bash"?Time.GetTicksMsec():null;
        LastStandStarted(track,clip,before);
        _accelerated=false;_waitingForRecovery=false;_followThrough=false;
        float speed=Math.Min(2,SignatureMoves.Rate);
        void Mix(float frames,float by=1)=>track.Call("set_mix_duration",frames/(60*by));
        void Start(float frame)=>track.Call("set_track_time",frame/60f);
        void Rate(float by)=>track.Call("set_time_scale",by);
        string? canonical=AsterNames.Canonical(clip);
        bool tired=PowerStateGraph.IsIdle(before)&&before!.Contains("health");
        if(AsterNames.IsBridge(clip)||clip is "strength_gain" or "witch_transform"){
            ++_aimTicket;
            _aimOwner=null;
            bool transition=AsterNames.IsCrown(clip);
            if(transition&&_burst is {IsCrown:true} coronation){
                // A native trigger during the reveal resumes this bridge on
                // the next draw. Hold the change of skin for witch_reveal.
                _transforming=true;
                bool pressed=_following.Count>0;
                float pace=pressed?Math.Min(2.7f,BladeTempo):1;
                Mix(_carryBlade>0?1.4f:Casting(before)?3.2f:6.8f,pace);
                Start(_carryBlade);
                // Resuming after the onset must not replay the coronation
                // or its event. Advance only across time already displayed.
                if(_carryBlade>0&&track.HasMethod("set_animation_last"))
                    track.Call("set_animation_last",_carryBlade/60f);
                Rate(pace);
                _carryBlade=0;
                coronation.ShowCast(this);
                return;
            }
            bool stitched=clip!.StartsWith("a3_take_");
            if(stitched&&_recoveryTime>0)Start(_recoveryTime);
            float handoff=stitched?Math.Clamp(1.7f+_recoveryTime*.33f,1.7f,8.4f):transition?(Casting(before)?3.2f:6.8f):5.4f;
            // A free idle gesture can still have the hand away from the
            // guard. Allow the wrist to settle as a new power takes over.
            if(!stitched && AsterNames.Canonical(before) is "reprise_listen" or "reprise_ribbon" or "reprise_exhale" or "reprise_vigil")
                handoff=Math.Max(handoff,9.6f);
            _recoveryTime=0;
            Mix(handoff,transition?1:speed);
            // A manual follow-up is already legal 18 (fast 9) frames
            // after the power lands. Unfold at 16 (fast 8), then restore
            // the authored drift at the actual reveal. No input lock.
            bool rising=transition&&Casting(before)&&SignatureMoves.Rate<=2;
            Rate(rising?1.35f*speed:transition?1:speed);
            return;
        }
        if(canonical is "reprise_listen" or "reprise_ribbon" or "reprise_exhale" or "reprise_vigil"){
            Mix(8);Rate(1);return;
        }
        if(clip==_pose.Draw){
            if(_stompOffset>0&&_pose.Key=="weighty"){
                Start(Math.Min(_stompOffset,Math.Max(0,_pose.Frames-.5f)));
                _stompOffset=0;_drawBlend=1.6f;Mix(_drawBlend,speed);Rate(speed);return;
            }
            _drawBlend=(Cutting(before)||Casting(before))?7:tired?5.6f:AsterCuts.Posing(before)?4.75f:3.12f;
            Mix(_drawBlend,speed);Rate(speed);return;
        }
        if(clip==_pose.Wait){Mix(1.9f,speed);Rate(1);return;}
        if(clip==_pose.Ease){Start(_cancelOffset);Mix(_cancelMix,speed);Rate(speed);return;}
        if(clip!=null&&AsterCuts.Casts.TryGetValue(clip,out var cast)){
            ++_aimTicket;
            _aimOwner=null;
            _rate=SignatureMoves.Rate;
            if(_burst is {Cast:true} owed){
                Start(_curtain.HasValue?Math.Max(_carryBlade,LastApproach(clip)):_carryBlade);
                float tempo=Math.Min(3.42f,BladeTempo);
                Rate(tempo);
                Mix(_carryBlade>0?1.75f:5.1f,tempo);
                _carryBlade=0;
                _castOffset=0;
                _castKey=null;
                owed.ShowCast(this);
                return;
            }
            bool fromCard=_castKey==clip;
            float start=fromCard&&_pose.Key==cast.Key?Math.Min(_pose.Frames,_castOffset):0;
            float blend=(canonical is "hiro_step_skill_guard" or "hiro_late_skill_guard")&&AsterNames.Canonical(before)=="hiro_bash"
                ?(canonical=="hiro_step_skill_guard"?4.3f:4.6f):Cutting(before)||Casting(before)?6.2f:
                before==_pose.Ease?5.5f:tired?5.2f:start<2.7f?3.65f:start<_pose.Frames*.68f?1.2f:Math.Clamp(_pose.Frames+.85f-start,1.55f,3.8f);
            if(before==_pose.Draw)blend=Math.Max(blend,CarryBlend(start));
            _castOffset=0;
            _castKey=null;
            Start(start);Rate(_rate);Mix(blend,_rate);
            if(fromCard)AlignImpact(track,cast.Hit-start,_castDelay);
            return;
        }
        if(clip!=null&&Cutting(clip)){
            _aimOwner=null;
            ++_aimTicket;
            _rate=SignatureMoves.Rate;
            var custom=AsterCuts.Blows.TryGetValue(clip,out var swing);
            bool continuing=custom&&swing.Return;
            if(!custom)_attackDelay=.15f;
            float start=canonical=="hiro_n1_instant_pair"?(_burst?.Lift??_firstFrame):custom&&!continuing?Math.Min(_pose.Frames,_releaseOffset):0;
            bool resuming=_carryBlade>0&&clip==before&&_burst!=null;
            if(resuming)start=_carryBlade;
            _carryBlade=0;
            _releaseOffset=0;
            float blend=continuing?(Cutting(before)?2.8f:5.2f):(Cutting(before)||Casting(before))?6.2f:
                before==_pose.Ease?5.5f:tired?5.2f:start<2.7f?3.65f:start<_pose.Frames*.68f?1.2f:Math.Clamp(_pose.Frames+.85f-start,1.55f,3.8f);
            if(custom&&!continuing&&before==_pose.Draw)
                blend=Math.Max(blend,CarryBlend(start));
            if(custom&&!continuing)EaseShortWindup(swing.Key,ref start,ref blend);
            float tempo=BladeTempo;
            if(_curtain.HasValue&&_rate>2&&_burst!=null)start=Math.Max(start,LastApproach(clip));
            Start(start);Rate(tempo);Mix(resuming?Math.Min(2f,blend):blend,tempo);
            AlignImpact(track,Contact(clip)-start);
            return;
        }
        if(canonical is "aster_stagger" or "aster_stagger_heavy" or "aster_stagger_ash"){
            ++_aimTicket;Mix(_interruptMix,speed);Rate(speed);return;
        }
        if(canonical is "duet_stagger" or "duet_guard_stagger" or "n1_hurt"){
            ++_aimTicket;Mix(PowerStateGraph.IsIdle(before)?2.2f:6,speed);Rate(speed);return;
        }
        if(Shield(clip)||canonical=="n1_cast"){
            bool parry=canonical is "duet_parry" or "duet_break_guard";
            if(!parry&&Shield(before))Start(5);
            Mix(Cutting(before)?8:parry?4.6f:4,speed);
            Rate(speed);return;
        }
        if(PowerStateGraph.IsIdle(clip)){
            bool changing=before!=clip&&PowerStateGraph.IsIdle(before);
            if(clip!="idle_loop"&&clip!=null&&!clip.Contains("health")){
                Mix(changing?20:before==_pose.Ease?7.8f:10);
                if(!changing&&before!=null)Start(0);
                return;
            }
            Mix(changing?20:clip!="idle_loop"?16:before==_pose.Ease?7.8f:9);
            if(clip=="idle_loop"&&!changing&&before!=null)Start(before==_pose.Ease?158:before=="duet_stagger"?32:153);
        }
    }
}
