using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Animation;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;

namespace HiroIronclad;

// A single shot of the original controller is used on track 0. The holder
// first exists when a card is selected by mouse, hotkey or controller.
// Neither hovering a card nor browsing the library enters this path.
[HarmonyPatch(typeof(NCardPlay),nameof(NCardPlay._Ready))]
internal static class N1Select
{
    private static void Postfix(NCardPlay __instance)
    {
        try
        {
            if(__instance.Holder?.CardModel is not CardModel card || Find(card) is not { } actor) return;
            int ticket=actor.N1SelectCard(card);
            if(ticket==0)return;
            bool finished=false;
            void End(bool played){
                if(finished)return;
                finished=true;
                actor.N1Released(ticket,played);
                Duet.Try("ash hold",()=>actor.EndPriming(played,ticket));
            }
            __instance.Connect(NCardPlay.SignalName.Finished,
                Callable.From<bool>(End),(uint)GodotObject.ConnectFlags.OneShot);
            __instance.TreeExiting+=()=>End(false);
            SignatureEffects.PrimeAsh(actor,card,ticket);
        }
        catch(Exception error){SignatureEffects.Warn(error);}
    }
    internal static PowerVisualContext? Find(CardModel card)
    {
        if((card.Type!=CardType.Attack&&!SkillMoves.Chosen(card,out _)) || !PowerVisualSystem.Settings.EnableSignatureMoves ||
           card.Owner?.Creature is not { } who)return null;
        return PowerVisualSystem.Creatures.TryGetValue(who,out var actor)?actor:null;
    }
}

[HarmonyPatch(typeof(CardModel),nameof(CardModel.OnPlayWrapper))]
internal static class N1Automatic
{
    private static void Prefix(CardModel __instance,bool isAutoPlay,bool skipCardPileVisuals)
    {
        try
        {
            if(!isAutoPlay || skipCardPileVisuals || SignatureMoves.Rate>2 ||
                N1Select.Find(__instance) is not { } actor)return;
            int ticket=actor.N1SelectCard(__instance);
            if(ticket!=0)actor.N1Released(ticket,true);
        }
        catch(Exception error){SignatureEffects.Warn(error);}
    }
}
