using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.ValueProps;

namespace HiroIronclad;

// The cue and end times are read from the same exported animation data as Spine.
// NativeCast is deliberately explicit. BurningPact's Cast is AFTER its hand choice.
internal readonly record struct CastBeat(string Phase,bool NativeCast,float Cue,float End);
internal static class SkillMoves
{
    internal static readonly Dictionary<Type,CastBeat> Map=new()
    {
        // @timings
        [typeof(Havoc)]=new("skill_havoc",false,.129f,.817f),
        [typeof(Cascade)]=new("skill_cascade",false,.184f,1.100f),
        [typeof(Taunt)]=new("skill_taunt",true,0.250f,0.830f),
        [typeof(DefendIronclad)]=new("skill_guard",false,0.140f,0.590f),
        [typeof(BattleTrance)]=new("skill_focus",false,0.170f,0.690f),
        [typeof(Bloodletting)]=new("skill_blood",true,0.250f,0.760f),
        [typeof(ShrugItOff)]=new("skill_shrug",false,0.140f,0.560f),
        [typeof(Stoke)]=new("skill_stoke",true,0.250f,0.860f),
        [typeof(BurningPact)]=new("skill_pact",true,0.250f,0.700f),
        [typeof(Dominate)]=new("skill_rule",true,0.250f,0.810f),
        [typeof(SecondWind)]=new("skill_wind",true,0.250f,0.850f),
        [typeof(Offering)]=new("skill_offer",false,0.140f,0.870f),
        [typeof(Colossus)]=new("skill_colossus",true,0.250f,0.890f),
        [typeof(Armaments)]=new("skill_arms",false,0.160f,0.670f),
        [typeof(TrueGrit)]=new("skill_grit",false,0.160f,0.640f),
        [typeof(Tremble)]=new("skill_tremble",true,0.250f,0.710f),
    };
    internal static readonly string[] Clips=(from form in new[]{"hiro_", "hiro_strength_", "hiro_witch_"}
        from phase in Map.Values.Select(b=>b.Phase).Concat(new[]{"skill_plain","step_skill_guard","late_skill_guard"}) select form+phase).ToArray();
    // A single switch governs both lifting and committing. Leaving a category
    // off must not show its ready pose while the unmodified trigger is used.
    internal static bool Chosen(CardModel card,out CastBeat beat)
    {
        beat=default;
        var opts=PowerVisualSystem.Settings;
        if(!opts.EnableSignatureMoves)return false;
        if(card.Type==CardType.Skill && opts.EnableSkillMoves){
            if(!Map.TryGetValue(card.GetType(),out beat)){
                // The native Cast may occur only after a choice. Let it drive
                // these known cards once, at the original point of resolution.
                bool native=card is BloodWall or Brand or EvilEye or ExpectAFight or ForgottenRitual or NotYet or PrimalForce or Rage;
                beat=new("skill_plain",native,native?.25f:.172f,1f);
            }
            return true;
        }
        if(card.Type==CardType.Power && opts.EnablePowerMoves){
            if(!PowerMoves.Map.TryGetValue(card.GetType(),out beat)){
                // These four emit the pose during resolution. Hellraiser
                // emits its visual while enqueued and may be auto-played.
                bool native=card is Aggression or Juggernaut or Corruption or Tank;
                beat=new("power_plain",native,native?.25f:.20f,1.333f);
            }
            return true;
        }
        return false;
    }
    internal static bool IsSkill(string name)=>name.Contains("_skill_",StringComparison.Ordinal);
}

internal sealed partial class PowerVisualContext
{
    // Pending choices are scoped to one actor and one real CardPlay. A nested card
    // can consume only its own Cast. The outer card resumes on CardPlayFinished.
    private sealed class OpenPlay(CardPlay play)
    {
        internal readonly CardPlay Play=play;
        internal CastBeat? Beat;
        internal bool Claimed;
        internal bool StompReady;
        internal bool ChallengeDrawn;
        internal Node2D? Visual,Early;
        internal float Alpha;
    }
    private readonly List<OpenPlay> _openPlays=[];
    private OpenPlay? _startingCast;
    internal bool Mine => LocalContext.IsMe(_creature);
    internal void PlayFinished(CardPlay play)
    {
        if(ReferenceEquals(_fiendPlay,play))ClosePyre();
        for(int i=_openPlays.Count-1;i>=0;i--)
        {
            var p=_openPlays[i];
            if(!ReferenceEquals(p.Play,play))continue;
            if(_startingCast==p)_startingCast=null;
            _openPlays.RemoveAt(i);
            if(!p.Claimed&&p.Beat is CastBeat unused&&_pose.Key==unused.Phase&&ReferenceEquals(play.Card,_aimOwner))
                N1Released(_aimTicket,false);
            return;
        }
    }
    internal bool BeginSkillOrPower(CardPlay play, NCreature node)
    {
        var opts=PowerVisualSystem.Settings;
        if(!opts.EnableSignatureMoves||!IsLive)return false;
        var card=play.Card;
        if(card is FiendFire&&opts.AttackLight)OpenPyre(play);
        NoteCardStart(play);
        bool ability=card.Type==CardType.Power;
        bool chosen=SkillMoves.Chosen(card,out var beat);
        OpenPlay? open=null;
        if(chosen||card is Stomp||card is FightMe&&opts.AttackLight&&SignatureMoves.Rate>2||_openPlays.Count!=0)
        {
            // Normally depth is one. Entries can outlive a lethal play if the combat
            // ends early. Destruction also clears these references.
            if(_openPlays.Count>=32)_openPlays.Clear();
            _openPlays.Add(open=new(play){StompReady=card is Stomp});
        }
        // Bespoke attacks and skills sync to their actual launch, including delayed
        // choices. Other cards keep their own animation and get only the category art.
        if(play.IsFirstInSeries && opts.EnableCutIns && opts.Allows(card.Type))
        {
            string? family=card.Type switch {
                CardType.Power when !chosen => "power",
                CardType.Attack when SignatureMoves.Resolve(card) is not string art||SignatureMoves.BodyOnly(art) => "attack",
                CardType.Skill when !chosen && opts.EnableSkillMoves => "skill",
                _ => null
            };
            if(family!=null)SignatureEffects.Cut(this,family,SignatureMoves.Rate);
        }
        // A cut-in is a room child of its own. Snapshot the insertion
        // point only after that optional panel, right before native OnPlay.
        if(card is Whirlwind && opts.AttackLight)
            SignatureEffects.MarkWind(play);
        if(!chosen||open==null)return false;
        if(beat.Phase=="skill_guard"&&AfterBash() is string bridge)beat=beat with {Phase=bridge};
        if(!CanStart(beat))
        {
            if(ability && play.IsFirstInSeries)SignatureEffects.Cut(this,"power",SignatureMoves.Rate);
            return false;
        }
        open.Beat=beat;
        if(!beat.NativeCast && AsterNames.Canonical(Current()) is not ("die" or "hurt" or "n1_hurt" or "relaxed_loop"))
            node.SetAnimationTrigger(ability?"PowerUp":"Cast");
        return true;
    }
    internal bool TakeCast(string clip)
    {
        if(_openPlays.Count==0)return false;
        var p=_openPlays[^1];
        if((PowerMoves.IsPower(clip) && PowerEnqueue.Early==this)||p.Claimed || p.Beat is not CastBeat beat || !clip.EndsWith(beat.Phase,StringComparison.Ordinal))return false;
        try
        {
            if(!IsLive)return false;
            var played=SignatureMoves.Clip(beat.Phase,Mode);
            if(played!=clip)return false;
            CaptureLift(clip,beat);
            _rate=SignatureMoves.Rate;
            p.Claimed=true;
            _startingCast=p;
            return true;
        }
        catch(Exception e){SignatureEffects.Warn(e);return false;}
    }
    private void StartCastEffects(string clip)
    {
        var pending=_startingCast;
        _startingCast=null;
        if(pending?.Beat is not CastBeat beat||SignatureMoves.Clip(beat.Phase,Mode)!=clip||
           !PowerVisualSystem.Settings.Allows(pending.Play.Card.Type))return;
        try
        {
            bool ability=PowerMoves.IsPower(clip);
            if(pending.Play.IsFirstInSeries)SignatureEffects.Cut(this,ability?"power":"skill",_rate);
            if(beat.Phase is "step_skill_guard" or "late_skill_guard")beat=beat with {Phase="skill_guard"};
            // The instant setting skips panels and release trails. Keep one
            // compact cast so a skill still has its own visual signature.
            pending.Visual=SignatureEffects.LitCast(this,beat,pending.Play,_rate,ability);
            if(ValidLayer(pending.Visual)&&pending.Early!=null)Recede(pending.Early,pending.Alpha);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    // In v0.115 the stock block flash is attached immediately before BlockGained.
    // Only soften that one sprite if the exact play has a live replacement, and
    // the spawn position and scene agree. No interception of CreatureCmd or audio.
    internal bool HasPaintedGuard(CardPlay play)
    {
        if(!IsLive||_openPlays.Count==0||!PowerVisualSystem.Settings.Allows(play.Card.Type))return false;
        var open=_openPlays[^1];
        if(!ReferenceEquals(open.Play,play)||!open.Claimed||!ValidLayer(open.Visual)||
           open.Visual!.HasMeta("hiro_fading")||open.Visual.GetMeta("hiro_card","").AsString()!=play.Card.Id.Entry)return false;
        return play.Card is DefendIronclad or Colossus or SecondWind or TrueGrit or Armaments or ShrugItOff or
            Taunt or BloodWall or EvilEye or ExpectAFight or Impervious or FlameBarrier or DemonicShield;
    }
    internal void ReceivedBlock(CardPlay play)
    {
        if(!IsLive || _openPlays.Count==0)return;
        var open=_openPlays[^1];
        if(!ReferenceEquals(open.Play,play) || !open.Claimed || open.Visual is not { } fx ||
            !GodotObject.IsInstanceValid(fx) || !fx.IsInsideTree() || fx.IsQueuedForDeletion())return;
        if(HasPaintedGuard(play)&&open.Beat?.Phase=="skill_plain"){fx.Call("block_pulse");return;}
        if(open.Beat is not CastBeat beat || beat.Phase is not
            ("skill_guard" or "step_skill_guard" or "late_skill_guard" or "skill_colossus" or "skill_wind" or "skill_grit" or "skill_arms" or "skill_shrug" or "skill_taunt"))return;
        if(Current() is not string active||!active.EndsWith(beat.Phase,StringComparison.Ordinal))return;
        var shield=JustAddedShield();
        if(shield==null)return;
        fx.Call("block_pulse");
        FadeShield(shield,beat.Phase is "skill_guard" or "step_skill_guard" or "late_skill_guard" or "skill_colossus" or "skill_wind" ? .055f : .16f);
    }
    internal void SharedGuard(Creature receiver,CardPlay play)
    {
        if(play.Card is not DemonicShield||!ReferenceEquals(play.Target,receiver)||!HasPaintedGuard(play))return;
        var shield=JustAddedShield(receiver);
        if(shield!=null)FadeShield(shield,.17f);
    }
    private Node2D? JustAddedShield(Creature? recipient=null)
    {
        var room=NCombatRoom.Instance;
        var node=room?.GetCreatureNode(recipient??_creature);
        var layer=room?.CombatVfxContainer;
        if(node==null||layer==null||layer.GetChildCount()<1)return null;
        // The stock scene is always appended just before the history event. If
        // another mod added anything since then, leave both sprites untouched.
        if(layer.GetChild(layer.GetChildCount()-1) is not Node2D shield ||
           shield.SceneFilePath!="res://scenes/vfx/vfx_block.tscn" || shield.HasMeta("hiro_soft_block") ||
           shield.GlobalPosition.DistanceSquaredTo(node.VfxSpawnPosition)>1f)return null;
        return shield;
    }
    private static void FadeShield(Node2D shield,float alpha)
    {
        shield.SetMeta("hiro_soft_block",true);
        shield.Modulate=new Color(shield.Modulate,Math.Min(alpha,shield.Modulate.A));
    }
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.BlockGained))]
internal static class SkillBlockVisual
{
    private static void Postfix(Creature receiver,CardPlay? cardPlay,int amount,ValueProp props)
    {
        try
        {
            if(cardPlay!=null && cardPlay.Player.Creature==receiver && PowerVisualSystem.Settings.Allows(cardPlay.Card.Type) &&
               PowerVisualSystem.Creatures.TryGetValue(receiver,out var actor))actor.ReceivedBlock(cardPlay);
            if(amount>0&&cardPlay?.Card is DemonicShield&&receiver!=cardPlay.Player.Creature&&
               PowerVisualSystem.Creatures.TryGetValue(cardPlay.Player.Creature,out var source))
                source.SharedGuard(receiver,cardPlay);
            PowerVisualContext.For(receiver)?.PowerBlock(amount,props,cardPlay);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.CardPlayFinished))]
internal static class SkillEnd
{
    private static void Postfix(CardPlay cardPlay)
    {
        try
        {
            if(PowerVisualSystem.Creatures.TryGetValue(cardPlay.Player.Creature,out var actor))
                actor.PlayFinished(cardPlay);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}
