using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models;
namespace HiroIronclad;
internal sealed partial class PowerVisualContext
{
    internal int CrystalCharge=>Math.Max(0,_creature.Block);
    private CardPlay? _fiendPlay;
    private readonly HashSet<CardModel> _fuel=new(ReferenceEqualityComparer.Instance);
    private Node2D? _embers;
    private void OpenPyre(CardPlay play){
        ClosePyre();
        _fiendPlay=play;
        foreach(var c in PileType.Hand.GetPile(play.Player).Cards)
            if(!ReferenceEquals(c,play.Card))_fuel.Add(c);
    }
    private void ClosePyre(){
        _fiendPlay=null;_fuel.Clear();
        if(Showable(_embers))_embers!.Call("release_fuel");
        _embers=null;
    }
    internal void BurnCard(CardModel card){
        if(!Plan.AttackLight||_fiendPlay==null||!_fuel.Remove(card)||_creature.IsDead||!IsLive||_won)return;
        if(!Showable(_embers)){
            HideMoment("rp_fuel");
            _embers=ShowMoment("rp_fuel",false,_fuel.Count+1);
        }
        _embers?.Call("one_fuel");
    }
    internal void LightPyre(int beat){
        if(Showable(_embers))_embers!.Call("one_flame",beat);
    }
}
[HarmonyPatch(typeof(CombatHistory),nameof(CombatHistory.CardExhausted))]
internal static class PyreSpent{
    static void Postfix(CardModel card)=>Duet.Try("fuel",()=>{
        if(card.Owner?.Creature is {} c && PowerVisualSystem.Creatures.TryGetValue(c,out var actor))actor.BurnCard(card);
    });
}
