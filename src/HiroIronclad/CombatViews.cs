using MegaCrit.Sts2.Core.Commands.Builders;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Combat;
using System.Reflection;

namespace HiroIronclad;

internal static class CombatViews
{
    // Only read the attack target to place effects. Never mutate the command.
    private static readonly Func<AttackCommand,Creature?>? target =
        typeof(AttackCommand).GetProperty("SingleTarget")?.GetMethod?.CreateDelegate<Func<AttackCommand,Creature?>>();
    private static readonly FieldInfo? legacyTarget = target==null
        ? typeof(AttackCommand).GetField("_singleTarget",BindingFlags.Instance|BindingFlags.NonPublic) : null;
    internal static Creature? Target(AttackCommand attack) =>
        target!=null ? target(attack) : legacyTarget?.GetValue(attack) as Creature;

    private static readonly Func<NCombatRoom,Creature,NCreature?> find =
        typeof(NCombatRoom).GetMethod("GetCreatureNodeIncludingDying",[typeof(Creature)])
            ?.CreateDelegate<Func<NCombatRoom,Creature,NCreature?>>() ?? ((room,who)=>room.GetCreatureNode(who));
    internal static NCreature? IncludingDying(Creature who) =>
        NCombatRoom.Instance is {} room ? find(room,who) : null;
}
