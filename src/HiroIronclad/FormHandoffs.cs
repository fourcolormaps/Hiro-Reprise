using Godot;
namespace HiroIronclad;

// All forms use the same card selection, command owner and timing gates.
// Only the animation chosen at those gates is form dependent.
internal static class AsterNames
{
    internal static readonly HiroVisualState[] Forms=[HiroVisualState.Normal,HiroVisualState.Strengthened,HiroVisualState.WitchForm];
    internal static HiroVisualState Playable(HiroVisualState form)
        =>form==HiroVisualState.WitchTransformation?HiroVisualState.WitchForm:form;
    internal static string Prefix(HiroVisualState form)=>form switch{
        HiroVisualState.Normal=>"",HiroVisualState.Strengthened=>"strength_",_=>"witch_"
    };
    internal static string Scene(string key,HiroVisualState mode){
        string f=Prefix(mode);
        if(key.StartsWith("reprise_",StringComparison.Ordinal))return "reprise_"+f+key[8..];
        if(key.StartsWith("duet_",StringComparison.Ordinal))return "duet_"+f+key[5..];
        return f+key;
    }
    internal static readonly string[] RepriseRequired=(from form in Forms
        from id in new[]{"n1_fall","n1_pulse","n1_recall","n1_arise","n1_yield","reprise_fall","reprise_recall",
            "duet_arrival","duet_mend","duet_mend_low","duet_mend_critical","duet_parry","duet_stagger","duet_break_guard","duet_guard_stagger",
            "aster_stagger","aster_stagger_heavy","aster_stagger_ash","duet_win","duet_quiet_loop","reprise_gate1","reprise_gate2","reprise_gate3",
            "reprise_listen","reprise_ribbon","reprise_exhale","reprise_vigil","reprise_smile","reprise_triumph","reprise_still_loop","relaxed_loop"}
        select Scene(id,form)).ToArray();
    internal static readonly string[] Bridges=[
        "a3_temper","a3_sheathe","a3_take_power_inflame","a3_take_skill_rule","a3_take_challenge","a3_take_challenge_rise",
        "a3_crown_iron","a3_crown_swift","a3_crown_swift_iron"
    ];
    internal static bool IsBridge(string? id)=>id!=null&&Array.IndexOf(Bridges,id)>=0;
    internal static bool IsCrown(string? id)=>id is "witch_transform" or "a3_crown_iron" or "a3_crown_swift" or "a3_crown_swift_iron";
    internal static string? Canonical(string? id)
    {
        if(id==null)return null;
        const StringComparison cmp=StringComparison.Ordinal;
        if(id.StartsWith("hiro_strength_",cmp)||id.StartsWith("hiro_witch_",cmp)||
           id.StartsWith("duet_strength_",cmp)||id.StartsWith("duet_witch_",cmp)||
           id.StartsWith("reprise_strength_",cmp)||id.StartsWith("reprise_witch_",cmp))
            return id.Replace("_strength_","_",cmp).Replace("_witch_","_",cmp);
        if(!id.StartsWith("strength_",cmp)&&!id.StartsWith("witch_",cmp))return id;
        string key=id[(id.IndexOf('_')+1)..];
        return key switch{
            "attack" or "attack_heavy" or "aster_stagger" or "aster_stagger_ash" or "aster_stagger_heavy" or "relaxed_loop"
                or "n1_fall" or "n1_pulse" or "n1_recall" or "n1_arise" or "n1_yield"=>key,
            "cast" or "hurt"=>"n1_"+key,
            _=>id
        };
    }
}

internal sealed partial class PowerVisualContext
{
    // These finishers start at the original hand-off frame. They run only
    // when actual Strength was granted, never because a card was lifted.
    private float _recoveryTime;
    private void FinishInNewForm(bool late=false)
    {
        if(!ReadyForN1||Mode!=HiroVisualState.Strengthened||_transforming||_stopped)return;
        string? route=Current() switch{
            "hiro_power_inflame"=>"a3_take_power_inflame",
            "hiro_skill_rule"=>"a3_take_skill_rule",
            "hiro_challenge"=>"a3_take_challenge",
            "hiro_challenge_rise"=>"a3_take_challenge_rise",
            _=>null
        };
        if(route==null||_waitingForRecovery)return;
        // Dominate and Fight Me may award strength after the return
        // marker. Enter at the live frame, never replay their contact.
        float offset=0;
        if(late){
            var key=Current()!;
            var shot=AsterCuts.Blows.TryGetValue(key,out var attack)?attack:AsterCuts.Casts[key];
            float since=CurrentFrames()-shot.Handoff;
            if(since<0)return;
            using var active=_state.GetCurrent(0);
            float length=(active?.GetAnimationEnd()??0)*60f-shot.Handoff;
            if(length<2)return;
            offset=Math.Min(since,Math.Max(0,length-7));
        }
        _recoveryTime=offset;
        _animator.SetTrigger(route);
    }
    private bool CrownQueued=>_following.Any(item=>item.IsCrown);
    // The combat state changes immediately. In instant mode prior hits may
    // still be on screen. Give the successful power the exact position of
    // its cast in the visual queue. A failed or repeated power never changes
    // to a bridge. No animation handler delays the command or the next card.
    private bool CarryCrown(int previousStrength)
    {
        if(SignatureMoves.Rate<=2||!PowerVisualSystem.Settings.EnableSignatureMoves)return false;
        if(BladeBusy&&Current()==_burst?.Expected){
            var due=_following.LastOrDefault();
            if(due==null||!due.Cast||AsterNames.Canonical(due.Expected)!="hiro_power_crown"){
                due=new AsterBurst(new object(),Engine.GetProcessFrames(),previousStrength>0?
                    HiroVisualState.Strengthened:HiroVisualState.Normal){Count=1,Lift=0};
                _following.Enqueue(due);
            }
            due.Expected=due.Form==HiroVisualState.Strengthened?"a3_crown_swift_iron":"a3_crown_swift";
            return true;
        }
        return false;
    }
    // A cast at fast speed can release the input one render tick before
    // the .34 s key. Let the *outgoing* skeleton deliver that marker during
    // the blend. Never re-enter the action or modify the next strike's clock.
    private bool PassCrownToCard(GodotObject incoming,string? clip)
    {
        if(!_demon||_won||_stopped||_creature.IsDead||SignatureMoves.Rate>2||
           !(Cutting(clip)||Casting(clip)||AsterCuts.Posing(clip))||
           !incoming.HasMethod("get_mixing_from"))return false;
        var prior=incoming.Call("get_mixing_from").AsGodotObject();
        if(prior==null||!GodotObject.IsInstanceValid(prior)||
           !prior.HasMethod("set_event_threshold")||!prior.HasMethod("set_track_time")||
           !AsterNames.IsCrown(new MegaCrit.Sts2.Core.Bindings.MegaSpine.MegaTrackEntry(prior).GetAnimationName()))return false;
        const float reveal=.34f;
        float played=prior.Call("get_track_time").AsSingle();
        if(played<0||played>=reveal)return false;
        // Spine tests mix fraction < event threshold. Include a final update
        // at exactly 1.0 after a rendering hitch. Only this unfinished crown
        // can cross its reveal, well before the .82 s completion marker.
        prior.Call("set_event_threshold",1.001f);
        prior.Call("set_track_time",reveal+.0001f);
        prior.Call("set_time_scale",1f);
        if(incoming.Call("get_mix_duration").AsSingle()<.046f)incoming.Call("set_mix_duration",.046f);
        return true;
    }
    private void CompleteCrown()
    {
        _transforming=false;
        ApplyAppearance();
        if(_burst is not {IsCrown:true} active||Current()!=active.Expected)return;
        ++_clipContacts;
        active.Cross(this);
        LiftAfterRecovery();
    }
    private void Crown(int previousStrength)
    {
        if(CarryCrown(previousStrength))return;
        var current=Current();
        bool cast=AsterNames.Canonical(current)=="hiro_power_crown";
        bool strong=cast?current=="hiro_strength_power_crown":previousStrength>0;
        // If the power was applied on the very same tick as its animation,
        // keep the missing lift as a short lead-in before the horns unfold.
        bool early=!cast||CurrentFrames()<27;
        string bridge=early?(strong?"a3_crown_swift_iron":"a3_crown_swift"):
           strong?"a3_crown_iron":"HiroWitchTransform";
        if(early&&SignatureMoves.Rate>2&&PowerVisualSystem.Settings.EnableSignatureMoves){
            _rate=SignatureMoves.Rate;
            _carryBlade=0;
            ChangeBurst(new AsterBurst(new object(),Engine.GetProcessFrames(),HiroVisualState.WitchForm){
                Expected=bridge,Count=1,Lift=0});
        }
        _transforming=true;
        _animator.SetTrigger(bridge);
    }
}
