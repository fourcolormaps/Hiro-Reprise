using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace HiroIronclad;

// CardModel.OnPlayWrapper records CardPlayStarted immediately before OnPlay.
// DefendIronclad.OnPlay only gains block and never requests Cast. Supply that
// missing presentation trigger after a real play starts, including auto/replays.
// No async wrapper, action-queue delay, SFX, or card/gameplay mutation is added.
[HarmonyPatch(typeof(CombatHistory), nameof(CombatHistory.CardPlayStarted))]
internal static class CardCastVisualPatch
{
    internal static bool ShouldCast(CardType type, bool ironclad, bool alive, bool hiroVisual)
        => (type == CardType.Skill || type == CardType.Power) && ironclad && alive && hiroVisual;

    private static void Postfix(CardPlay cardPlay)
    {
        try
        {
            var player = cardPlay.Player;
            if (player?.Character is not Ironclad || player.Creature.IsDead) return;

            var node = NCombatRoom.Instance?.GetCreatureNode(player.Creature);
            if(node!=null && PowerVisualSystem.Creatures.TryGetValue(player.Creature,out var actor)){
                actor.TimeReversal=cardPlay.Card is MegaCrit.Sts2.Core.Models.Cards.NotYet;
                SignatureEffects.ObserveCost(cardPlay,actor);
                if(actor.BeginSkillOrPower(cardPlay,node))return;
            }
            if (cardPlay.Card.Type is not (CardType.Skill or CardType.Power)) return;
            var spine = node?.Visuals.GetNodeOrNull<Node2D>("Visuals");
            if (!ShouldCast(cardPlay.Card.Type, true, true, spine?.HasMeta("hiro_ironclad_skin") == true)) return;
            string? current = node!.Visuals.SpineAnimation.GetCurrentAnimationName();
            if (current is "die" or "hurt" or "cast" or "n1_hurt" or "n1_cast") return;
            // Use the retained game animator so completion returns to the proper
            // normal/low-health idle. Explicit card animations can still override.
            node.SetAnimationTrigger("Cast");
        }
        catch (Exception error)
        {
            GD.PushWarning("[HiroIronclad] Skill cast visual skipped: " + error.Message);
        }
    }
}
