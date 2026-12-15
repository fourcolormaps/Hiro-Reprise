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
        from beat in Map.Values select form+beat.Phase).ToArray();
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
        internal Node2D? Visual;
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
            return;
        }
    }
    internal bool BeginSkillOrPower(CardPlay play, NCreature node)
    {
        var opts=PowerVisualSystem.Settings;
        if(!opts.EnableSignatureMoves||!IsLive)return false;
        var card=play.Card;
        if(card is FiendFire&&opts.EnableFiendFire&&opts.EnableCardEffects)OpenPyre(play);
        NoteCardStart(play);
        bool ability=card.Type==CardType.Power;
        CastBeat beat=default;
        bool chosen=ability ? opts.EnablePowerMoves && PowerMoves.Map.TryGetValue(card.GetType(),out beat)
                            : opts.EnableSkillMoves && SkillMoves.Map.TryGetValue(card.GetType(),out beat);
        if(card is Taunt&&!opts.EnableTaunt||card is Barricade&&!opts.EnableBastion)chosen=false;
        OpenPlay? open=null;
        if(chosen||_openPlays.Count!=0)
        {
            // Normally depth is one. Entries can outlive a lethal play if the combat
            // ends early. Destruction also clears these references.
            if(_openPlays.Count>=32)_openPlays.Clear();
            _openPlays.Add(open=new(play));
        }
        // Bespoke attacks and skills sync to their actual launch, including delayed
        // choices. Other cards keep their own animation and get only the category art.
        if(play.IsFirstInSeries && opts.EnableCutIns && opts.EnableCardEffects)
        {
            string? family=card.Type switch {
                CardType.Power when !chosen => "power",
                CardType.Attack when SignatureMoves.Resolve(card)==null => "attack",
                CardType.Skill when !chosen && opts.EnableSkillMoves => "skill",
                _ => null
            };
            if(family!=null)SignatureEffects.Cut(this,family,SignatureMoves.Rate);
        }
        if(!chosen||open==null)return false;
        if(!CanStart(beat))
        {
            if(ability && play.IsFirstInSeries)SignatureEffects.Cut(this,"power",SignatureMoves.Rate);
            return false;
        }
        open.Beat=beat;
        if(!beat.NativeCast && Current() is not ("die" or "hurt" or "relaxed_loop"))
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
            if(!IsLive || SignatureMoves.Clip(beat.Phase,Mode)!=clip)return false;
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
        if(pending?.Beat is not CastBeat beat||!clip.EndsWith(beat.Phase,StringComparison.Ordinal)||
           !PowerVisualSystem.Settings.EnableCardEffects)return;
        try
        {
            bool ability=PowerMoves.IsPower(clip);
            if(pending.Play.IsFirstInSeries)SignatureEffects.Cut(this,ability?"power":"skill",_rate);
            if(_rate<=2f)pending.Visual=ability ? SignatureEffects.Power(this,beat,pending.Play,_rate)
                                              : SignatureEffects.Skill(this,beat,pending.Play,_rate);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    // In v0.115 the stock block flash is attached immediately before BlockGained.
    // Only soften that one sprite if the exact play has a live replacement, and
    // the spawn position and scene agree. No interception of CreatureCmd or audio.
    internal void ReceivedBlock(CardPlay play)
    {
        if(!IsLive || _openPlays.Count==0)return;
        var open=_openPlays[^1];
        if(!ReferenceEquals(open.Play,play) || !open.Claimed || open.Visual is not { } fx ||
            !GodotObject.IsInstanceValid(fx) || !fx.IsInsideTree() || fx.IsQueuedForDeletion())return;
        if(open.Beat is not CastBeat beat || beat.Phase is not
            ("skill_guard" or "skill_colossus" or "skill_wind" or "skill_grit" or "skill_arms" or "skill_shrug" or "skill_taunt"))return;
        if(Current() is not string active||!active.EndsWith(beat.Phase,StringComparison.Ordinal))return;
        var shield=JustAddedShield();
        if(shield==null)return;
        fx.Call("block_pulse");
        FadeShield(shield,beat.Phase is "skill_guard" or "skill_colossus" or "skill_wind" ? .055f : .16f);
    }
    private Node2D? JustAddedShield()
    {
        var room=NCombatRoom.Instance;
        var node=room?.GetCreatureNode(_creature);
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
            if(cardPlay!=null && cardPlay.Player.Creature==receiver && PowerVisualSystem.Settings.EnableCardEffects &&
               PowerVisualSystem.Creatures.TryGetValue(receiver,out var actor))actor.ReceivedBlock(cardPlay);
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
