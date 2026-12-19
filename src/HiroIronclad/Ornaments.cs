using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Map;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Screens.Map;
using MegaCrit.Sts2.Core.Runs;
using System.Reflection;
namespace HiroIronclad;
internal static partial class Edition
{
    internal static ImageTexture? seal,shield,dial;
    internal static Node2D? Mount(Control host,string key,Texture2D? image=null,int layer=-1){
        string name="Hiro_"+key;
        if(host.GetNodeOrNull<Node2D>(name) is {} old)return old.HasMeta("hiro_duet")?old:null;
        var fx=Duet.NewLayer(name);
        if(fx==null)return null;
        try{
            host.AddChild(fx);
            if(!fx.HasMethod("ornament")){fx.QueueFree();return null;}
            if(layer>=0&&layer<host.GetChildCount())host.MoveChild(fx,layer);
            fx.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
            fx.Call("ornament",key,(Variant)image!,Opt.EffectTier);
            return fx;
        }catch{fx.QueueFree();throw;}
    }
    internal static void Energy(NEnergyCounter view,Player player)
    {
        if(player?.Character is not Ironclad||!LocalContext.IsMe(player))return;
        WatchHud(view);
        if(!Opt.EnableEnergyClock)return;
        var label=view.GetNodeOrNull<Control>("Label");
        var old=view.GetNodeOrNull<Control>("%Layers");
        dial??=Texture("dial");
        if(old==null||label==null||dial==null||player.PlayerCombatState is not {} pc)return;
        var clock=Mount(view,"dial",dial,label.GetIndex());
        if(clock==null)return;
        clock.Call("energy",pc.Energy,pc.MaxEnergy);
        Cover(clock,old,"disc",true);
        Cover(clock,view.GetNodeOrNull<CanvasItem>("%EnergyVfxBack"),"back",true);
        Cover(clock,view.GetNodeOrNull<CanvasItem>("%EnergyVfxFront"),"front",true);
    }
    internal static void Seal(NEndTurnButton view,CombatState? state)
    {
        if(state==null||LocalContext.GetMe(state)?.Character is not Ironclad)return;
        WatchHud(view);
        if(!Opt.EnableSealButton)return;
        var holder=view.GetNodeOrNull<Control>("Visuals");
        var label=holder?.GetNodeOrNull<Control>("Label");
        var original=holder?.GetNodeOrNull<TextureRect>("Image");
        var glow=holder?.GetNodeOrNull<TextureRect>("Glow");
        seal??=Texture("seal");
        if(holder==null||label==null||original==null||glow==null||seal==null)return;
        var plate=Mount(holder,"seal",seal,label.GetIndex());
        if(plate==null)return;
        plate.Call("end_state",original,glow);
        foreach(string key in new[]{"Image","Glow","GlowVfx"})
            if(holder.GetNodeOrNull<CanvasItem>(key) is {} layer)
                Cover(plate,layer,key);
    }
    internal static void Frame(NHealthBar bar,Creature? actor)
    {
        if(actor?.Player?.Character is not Ironclad||!LocalContext.IsMe(actor)||!bar.IsInsideTree())return;
        WatchHud(bar);
        if(!Opt.EnableCrystalHealth)return;
        var block=bar.GetNodeOrNull<Control>("%BlockContainer");
        var life=bar.GetNodeOrNull<Control>("%HpBarContainer");
        var label=bar.GetNodeOrNull<Control>("%HpLabel");
        if(life==null||block==null||label==null||label.GetParent()!=life)return;
        var fx=Mount(life,"vines",null,label.GetIndex());
        if(fx==null)return;
        fx.Call("thorn",actor.GetHpPercentRemaining(),actor.Block);
        if(block.GetNodeOrNull<TextureRect>("BlockIcon") is {} gem&&(shield??=Texture("aegis")) is {} stone){
            CoverGem(fx,gem,stone);
        }
    }
    private static readonly FieldInfo MapState=AccessTools.Field(typeof(NMapScreen),"_runState");
    private static readonly FieldInfo MapNodes=AccessTools.Field(typeof(NMapScreen),"_mapPointDictionary");
    internal static void Route(NMapScreen screen)
    {
        if(!screen.IsInsideTree()||
            MapState.GetValue(screen) is not RunState run||run.Players.Count!=1||LocalContext.GetMe(run)?.Character is not Ironclad||
            MapNodes.GetValue(screen) is not Dictionary<MapCoord,NMapPoint> dots)return;
        WatchHud(screen);
        if(!Opt.EnableRoseRoute)return;
        var trails=screen.GetNodeOrNull<Control>("TheMap/Paths");
        var marker=screen.GetNodeOrNull<NMapMarker>("TheMap/MapMarker");
        if(trails==null||marker==null||(seal??=Texture("seal"))==null)return;
        var pen=Mount(trails,"ink");
        var stamp=Mount(marker,"stamp",seal);
        if(pen==null||stamp==null)return;
        // Keep the native marker and all of its position/flip/visibility tweens.
        Cover(stamp,marker,"marker");
        var way=new List<Vector2>();
        foreach(var id in run.VisitedMapCoords){
            if(dots.TryGetValue(id,out var dot)&&GodotObject.IsInstanceValid(dot)&&dot.IsInsideTree())
                way.Add(trails.GetGlobalTransform().AffineInverse()*(dot.GetGlobalTransform()*(dot.Size*.5f)));
        }
        pen.Call("ink_path",way.ToArray());
    }
}
[HarmonyPatch(typeof(NEnergyCounter),"RefreshLabel")]
internal static class RoseEnergy
{
    static void Postfix(NEnergyCounter __instance,Player ____player)
        =>Duet.Try("dial",()=>Edition.Energy(__instance,____player));
}
[HarmonyPatch(typeof(NHealthBar),nameof(NHealthBar.RefreshValues))]
internal static class RoseVitals
{
    static void Postfix(NHealthBar __instance,Creature ____creature)
        =>Duet.Try("hp",()=>Edition.Frame(__instance,____creature));
}
[HarmonyPatch(typeof(NEndTurnButton),nameof(NEndTurnButton.Initialize))]
internal static class RoseButton
{
    static void Postfix(NEndTurnButton __instance,CombatState state)=>Duet.Try("seal",()=>Edition.Seal(__instance,state));
}
[HarmonyPatch(typeof(NEndTurnButton),"_Ready")]
internal static class RoseButtonReady
{
    static void Postfix(NEndTurnButton __instance,CombatState? ____combatState)=>Duet.Try("seal",()=>Edition.Seal(__instance,____combatState));
}
[HarmonyPatch]
internal static class OnTurnPress
{
    static IEnumerable<MethodBase> TargetMethods(){
        foreach(var id in new[]{"OnPress","OnFocus","OnUnfocus","OnRelease","CallReleaseLogic"})
            if(AccessTools.DeclaredMethod(typeof(NEndTurnButton),id) is {} slot)yield return slot;
    }
    static void Postfix(NEndTurnButton __instance,MethodBase __originalMethod)=>Duet.Try("seal input",()=>
        __instance.GetNodeOrNull<Node2D>("Visuals/Hiro_seal")?.Call("press",__originalMethod.Name));
}
[HarmonyPatch]
internal static class MapInk
{
    static IEnumerable<MethodBase> TargetMethods(){
        foreach(var id in new[]{"Open","InitMarker","RefreshAllPointVisuals","RecalculateTravelability"})
            if(AccessTools.DeclaredMethod(typeof(NMapScreen),id) is {} hook)yield return hook;
    }
    static void Postfix(NMapScreen __instance)=>Duet.Try("route",()=>Edition.Route(__instance));
}
