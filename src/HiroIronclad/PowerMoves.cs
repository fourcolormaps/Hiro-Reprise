using System.Reflection;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;

namespace HiroIronclad;

internal static class PowerMoves
{
    internal static readonly Dictionary<Type,CastBeat> Map=new()
    {
        // @power-beats
        [typeof(Barricade)]=new("power_bastion",true,0.250f,0.980f),
        [typeof(Vicious)]=new("power_vicious",true,0.250f,0.740f),
        [typeof(Rupture)]=new("power_rupture",false,0.180f,0.780f),
        [typeof(Inferno)]=new("power_inferno",true,0.250f,0.930f),
        [typeof(CrimsonMantle)]=new("power_mantle",true,0.250f,0.850f),
        [typeof(Inflame)]=new("power_inflame",false,0.160f,0.730f),
        [typeof(Unmovable)]=new("power_anchor",true,0.250f,0.880f),
        [typeof(FeelNoPain)]=new("power_glass",false,0.180f,0.840f),
        [typeof(Cruelty)]=new("power_cruelty",true,0.250f,0.840f),
        [typeof(Pyre)]=new("power_pyre",false,0.170f,0.850f),
        [typeof(DarkEmbrace)]=new("power_embrace",true,0.250f,0.950f),
        [typeof(Stampede)]=new("power_stampede",false,0.180f,0.730f),
        [typeof(DemonForm)]=new("power_crown",true,0.250f,1.020f),
        [typeof(StoneArmor)]=new("power_stone",false,0.200f,0.850f),
        [typeof(Juggling)]=new("power_juggle",true,0.250f,0.890f),
    };
    internal static readonly string[] Clips=(from form in new[]{"hiro_","hiro_strength_","hiro_witch_"}
        from phase in Map.Values.Select(b=>b.Phase).Append("power_plain") select form+phase).ToArray();
    internal static bool IsPower(string clip)=>clip.Contains("_power_",StringComparison.Ordinal);
    internal static bool Enabled=>PowerVisualSystem.Settings.EnableSignatureMoves && PowerVisualSystem.Settings.EnablePowerMoves;
    internal static bool Effects=>Enabled && PowerVisualSystem.Settings.PowerLight && SignatureEffects.HasPowers;
    internal static bool Respond=>Effects && PowerVisualSystem.Settings.EnablePowerResponses;
}

// Inflame, Pyre and Hellraiser play a generic PowerUp while being enqueued, sometimes long
// before the card actually resolves. Scope exclusion to the same actor and the
// synchronous part of the enqueue callback. Neither the Task nor SFX are changed.
[HarmonyPatch]
internal static class PowerEnqueue
{
    [ThreadStatic] internal static PowerVisualContext? Early;
    private static IEnumerable<MethodBase> TargetMethods()
    {
        yield return AccessTools.DeclaredMethod(typeof(Inflame),nameof(Inflame.OnEnqueuePlayVfx));
        yield return AccessTools.DeclaredMethod(typeof(Pyre),nameof(Pyre.OnEnqueuePlayVfx));
        yield return AccessTools.DeclaredMethod(typeof(Hellraiser),nameof(Hellraiser.OnEnqueuePlayVfx));
    }
    private static void Prefix(CardModel __instance,out PowerVisualContext? __state)
    {
        __state=Early;Early=null;
        try
        {
            if(PowerMoves.Enabled && __instance.Owner?.Creature is Creature who &&
               PowerVisualSystem.Creatures.TryGetValue(who,out var context) && context.IsLive &&
               SkillMoves.Chosen(__instance,out var beat) && context.CanStart(beat))
                Early=context;
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
    private static void Finalizer(PowerVisualContext? __state)=>Early=__state;
}

internal sealed partial class PowerVisualContext
{
    internal bool CanStart(CastBeat beat)
    {
        string name=SignatureMoves.Clip(beat.Phase,Mode);
        return _controller.HasAnimation(name) && _animator.HasTrigger(name);
    }
    internal bool AllowGenericPowerUp()=>PowerEnqueue.Early!=this;
}


internal sealed partial class PowerVisualContext
{
    internal bool HasReplacement(PowerModel power)
    {
        if(!PowerMoves.Effects||!IsLive||_openPlays.Count==0)return false;
        var current=_openPlays[^1];
        if(!current.Claimed||!ReferenceEquals(current.Visual,_recentPower)||!ValidLayer(current.Visual))return false;
        var card=current.Play.Card;
        // Only the corresponding icon inside this play. Generic grants from
        // unrelated sources and all other characters keep their presentation.
        return card switch
        {
            Inflame=>power is StrengthPower,
            StoneArmor=>power is PlatingPower,
            _=>card.Type==CardType.Power && LightBook.Treatment(card.Id.Entry)>0 &&
               power.GetType().Name==card.GetType().Name+"Power"
        };
    }
}
[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Nodes.Vfx.NPowerAppliedVfx),"Create")]
internal static class PowerIconClarity
{
    private static void Soften(MegaCrit.Sts2.Core.Nodes.Vfx.NPowerAppliedVfx node)
    {
        // Only the icon is dimmed. Text, buff bar, sound and native timers remain.
        foreach(string path in new[]{"Icon","Icon/IconEcho"})
        {
            var icon=node.GetNodeOrNull<TextureRect>(path);
            if(icon!=null)icon.SelfModulate=new Color(icon.SelfModulate,icon.SelfModulate.A*.12f);
        }
        node.SetMeta("hiro_power_readable",true);
    }
    private static void Postfix(PowerModel power, MegaCrit.Sts2.Core.Nodes.Vfx.NPowerAppliedVfx? __result)
    {
        try
        {
            if(__result==null)return;
            if(power is StrengthPower&&power.Applier is { } caster&&caster!=power.Owner&&
               PowerVisualSystem.Creatures.TryGetValue(caster,out var donor)&&donor.HasSkillIcon(power)){
                Soften(__result);
                return;
            }
            if(!PowerVisualSystem.Creatures.TryGetValue(power.Owner,out var context))return;
            if(context.HasSkillIcon(power)){Soften(__result);return;}
            if(!PowerMoves.Effects)return;
            if(power is TankPower && Duet.Script!=null && Duet.Settings.EnableEmaEffects){
                __result.Ready+=()=>{if(context.HasShelter)Soften(__result);};
                return;
            }
            if(context.HasReplacement(power)){Soften(__result);return;}
            if(!PowerMoves.Respond || power is not StrengthPower)return;
            var frame=Engine.GetProcessFrames();
            // The game schedules this scene with CallDeferred. Wait for the
            // matching amount-change event, keyed to the same frame and actor.
            __result.Ready+=()=>{
                try
                {
                    if(context.ShowedResponse("rupture",frame)||context.ShowedResponse("crown",frame))
                        Soften(__result);
                }catch(Exception ex){SignatureEffects.Warn(ex);}
            };
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}

[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Nodes.Vfx.NPowerFlashVfx),"Create")]
internal static class PowerFlashClarity
{
    private static void Postfix(PowerModel power,MegaCrit.Sts2.Core.Nodes.Vfx.NPowerFlashVfx? __result)
    {
        try
        {
            if(__result==null)return;
            if(power is ThornsPower){
                PowerVisualContext.ReflectedIcon(power.Owner,__result);
                return;
            }
            if(PowerVisualContext.For(power.Owner) is not { } actor)return;
            string? kind=power switch{
                ViciousPower=>"vicious",JugglingPower=>"juggle",DemonFormPower=>"crown",
                CrimsonMantlePower=>"mantle",PlatingPower=>"stone",_=>null};
            if(kind==null)return;
            var frame=Engine.GetProcessFrames();
            __result.Ready+=()=>{
                try
                {
                    if(!actor.ShowedResponse(kind,frame))return;
                    __result.Modulate=new Color(__result.Modulate,__result.Modulate.A*.12f);
                    __result.SetMeta("hiro_echo_readable",kind);
                }
                catch(Exception e){SignatureEffects.Warn(e);}
            };
        }
        catch(Exception e){SignatureEffects.Warn(e);}
    }
}
