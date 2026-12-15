using System.Reflection;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Combat.History.Entries;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.GameActions.Multiplayer;
using MegaCrit.Sts2.Core.Hooks;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.ValueProps;

namespace HiroIronclad;

internal sealed partial class PowerVisualContext
{
    private readonly HashSet<PowerModel> _listening=[];
    private PlatingPower? _stone;
    private CardModel? _stampedeCard;
    private bool _crownReveal;
    private CardPlay? _guarded;
    private Task? _glassGrant;
    private bool _insideGlass;
    internal static PowerVisualContext? For(Creature? owner) =>
        owner!=null && PowerMoves.Respond && PowerVisualSystem.Creatures.TryGetValue(owner,out var actor) &&
        actor.IsLive ? actor : null;
    private void Listen(PowerModel power)
    {
        if(!PowerMoves.Respond || power is not (CrimsonMantlePower or DemonFormPower or JugglingPower or PlatingPower))return;
        if(_listening.Add(power))power.Flashed+=PowerFlashed;
    }
    private void Forget(PowerModel power)
    {
        if(_listening.Remove(power))power.Flashed-=PowerFlashed;
        if(power==_stone)_stone=null;
        if(power is DemonFormPower)_crownReveal=false;
    }
    private void ClearPowerEvents()
    {
        foreach(var p in _listening)p.Flashed-=PowerFlashed;
        _listening.Clear();_stone=null;CancelPowerBeats();
    }
    private void CancelPowerBeats()
    {
        EndResponses();_stampedeCard=null;_guarded=null;_glassGrant=null;_insideGlass=false;_crownReveal=false;
    }
    private void PowerFlashed(PowerModel power)
    {
        // These powers flash only inside their own live, successful branches.
        if(power is CrimsonMantlePower)Respond("mantle");
        else if(power is DemonFormPower)Respond("crown");
        else if(power is JugglingPower)Respond("juggle",index:3);
        else if(power is PlatingPower && power==_stone)Respond("stone");
    }
    internal void ArmStone(PlatingPower power){_stone=power;Listen(power);}
    internal void EnterCard(CardModel card,bool fromStampede)=>_stampedeCard=fromStampede?card:null;
    private void NoteCardStart(CardPlay play)
    {
        if(!PowerMoves.Respond)return;
        try
        {
            bool stamped=ReferenceEquals(_stampedeCard,play.Card);
            _stampedeCard=null;
            if(play.Card.Type!=CardType.Attack)return;
            if(stamped && play.IsAutoPlay && play.IsFirstInSeries)Respond("stampede",play.Target);
            if(_creature.GetPower<JugglingPower>()==null || _creature.CombatState is not { } state)return;
            int n=CombatManager.Instance.History.CardPlaysStarted.Count(x=>x.CardPlay.Player==play.Player &&
                x.CardPlay.Card.Type==CardType.Attack && x.HappenedThisTurn(state));
            if(n==1 || n==2)Respond("juggle_pip",index:n);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    // A real block grant can be delayed by modifiers. Observe the original Task
    // without adding an await, new action, random draw, or queue delay.
    internal void BeginGlass(){_insideGlass=true;_glassGrant=null;}
    internal void EndGlass(Task? grant)
    {
        if(_insideGlass && grant!=null && !grant.IsCompleted)_glassGrant=grant;
        _insideGlass=false;
    }
    internal void PowerBlock(int amount,ValueProp props,CardPlay? play)
    {
        if(amount<=0 || !PowerMoves.Respond || !IsLive)return;
        if(play==null)
        {
            if((_insideGlass || _glassGrant is { IsCompleted:false }) && props==ValueProp.Unpowered)
            {
                _insideGlass=false;_glassGrant=null;
                var shield=JustAddedShield();
                if(Respond("glass") && shield!=null)FadeShield(shield,.13f);
            }
            else
            {
                if(_glassGrant is { IsCompleted:true })_glassGrant=null;
                if(_stone!=null && props==ValueProp.Unpowered && ShowedResponse("stone",Engine.GetProcessFrames()) &&
                   JustAddedShield() is { } shield)FadeShield(shield,.12f);
            }
            return;
        }
        if(_creature.GetPower<UnmovablePower>() is not { } anchor || play.Player.Creature!=_creature ||
            !props.IsCardOrMonsterMove() || ReferenceEquals(play,_guarded) || _creature.CombatState is not { } state)return;
        int earlier=CombatManager.Instance.History.Entries.OfType<BlockGainedEntry>()
            .Where(x=>x.CardPlay!=null && !ReferenceEquals(x.CardPlay,play) && x.CardPlay.Player==play.Player &&
                x.Props.IsCardOrMonsterMove() && x.HappenedThisTurn(state))
            .DistinctBy(x=>x.CardPlay).Take(anchor.Amount).Count();
        if(earlier<anchor.Amount){_guarded=play;Respond("anchor");}
    }
}

// No modifier methods are hooked. Those run for previews, tooltips and AI queries.
[HarmonyPatch(typeof(Hook),nameof(Hook.AfterPowerAmountChanged))]
internal static class PowerResultVisual
{
    private static void Prefix(PlayerChoiceContext choiceContext,PowerModel power,decimal amount,Creature? applier,CardModel? cardSource)
    {
        if(!PowerMoves.Respond||amount<=0)return;
        try
        {
            if(power is StrengthPower && PowerVisualContext.For(power.Owner) is { } actor)
            {
                if(choiceContext.LastInvolvedModel is RupturePower source && source.Owner==power.Owner)
                    actor.Respond("rupture");
                else if(cardSource is Inflame && applier==power.Owner)
                    actor.Respond("inflame");
            }
            else if(power is PlatingPower armor && cardSource is StoneArmor && applier==power.Owner)
                PowerVisualContext.For(power.Owner)?.ArmStone(armor);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(ViciousPower),nameof(ViciousPower.AfterPowerAmountChanged))]
internal static class ViciousResultVisual
{
    private static void Prefix(ViciousPower __instance,PowerModel power,decimal amount,Creature? applier)
    {
        try
        {
            if(power is VulnerablePower && amount>0 && applier==__instance.Owner)
                PowerVisualContext.For(applier)?.Respond("vicious",power.Owner);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.DamageReceived))]
internal static class CrueltyResultVisual
{
    private static void Postfix(Creature receiver,Creature? dealer,DamageResult result)
    {
        try
        {
            if(!PowerMoves.Respond || dealer==null || !result.Props.IsPoweredAttack() ||
               (result.UnblockedDamage<=0 && result.BlockedDamage<=0) || receiver.GetPower<VulnerablePower>()==null)return;
            var owner=dealer.GetPower<CrueltyPower>()?.Owner??dealer.PetOwner?.Creature.GetPower<CrueltyPower>()?.Owner;
            if(owner!=null && receiver!=owner)PowerVisualContext.For(owner)?.Respond("cruelty",receiver);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}


[HarmonyPatch(typeof(Hook),nameof(Hook.AfterEnergyReset))]
internal static class PyreResultVisual
{
    private static void Prefix(Player player)
    {
        try
        {
            if(PowerVisualContext.For(player.Creature) is { } actor &&
               player.Creature.GetPower<PyrePower>()!=null)actor.Respond("pyre");
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(Hook),nameof(Hook.AfterCardDrawn))]
internal static class EmbraceResultVisual
{
    private static void Prefix(PlayerChoiceContext choiceContext,CardModel card,bool fromHandDraw)
    {
        try
        {
            if(!fromHandDraw && choiceContext.LastInvolvedModel is DarkEmbracePower source &&
               source.Owner==card.Owner.Creature)PowerVisualContext.For(source.Owner)?.Respond("embrace",card:card);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(CardModel),nameof(CardModel.OnPlayWrapper))]
internal static class StampedeCardVisual
{
    private static void Prefix(CardModel __instance,PlayerChoiceContext choiceContext,bool isAutoPlay)
    {
        try
        {
            if(PowerVisualContext.For(__instance.Owner?.Creature) is { } actor)
                actor.EnterCard(__instance,isAutoPlay && choiceContext.LastInvolvedModel is StampedePower power &&
                    power.Owner==__instance.Owner?.Creature);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(FeelNoPainPower),nameof(FeelNoPainPower.AfterCardExhausted))]
internal static class GlassResultVisual
{
    private static void Prefix(FeelNoPainPower __instance,CardModel card,out PowerVisualContext? __state)
    {
        __state=null;
        try
        {
            if(card.Owner.Creature==__instance.Owner)
            {
                __state=PowerVisualContext.For(__instance.Owner);
                __state?.BeginGlass();
            }
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    private static void Finalizer(PowerVisualContext? __state,Task? __result)=>__state?.EndGlass(__result);
}

// The engine emits a burst for each actual Inferno target in the synchronous
// opening of AfterDamageReceived. The scope cannot survive an await.
[HarmonyPatch(typeof(InfernoPower),nameof(InfernoPower.AfterDamageReceived))]
internal static class InfernoVisual
{
    [ThreadStatic] internal static PowerVisualContext? Source;
    private static void Prefix(InfernoPower __instance,Creature target,DamageResult result,out PowerVisualContext? __state)
    {
        __state=Source;Source=null;
        try
        {
            if(result.UnblockedDamage>0 && target==__instance.Owner && target.CombatState?.CurrentSide==target.Side)
                Source=PowerVisualContext.For(target);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    private static void Finalizer(PowerVisualContext? __state)=>Source=__state;
}

[HarmonyPatch(typeof(NFireBurstVfx),nameof(NFireBurstVfx.Create),new[]{typeof(Creature),typeof(float)})]
internal static class InfernoMark
{
    private static void Postfix(Creature creature,NFireBurstVfx? __result)
    {
        try
        {
            if(__result!=null && InfernoVisual.Source is { } actor && actor.Respond("inferno",creature))
                __result.Modulate=new Color(.89f,.17f,.33f,.34f);
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}
