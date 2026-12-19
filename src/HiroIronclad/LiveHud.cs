using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Screens.Map;

namespace HiroIronclad;

// Remember the actual native display state on our own decorative layer. The
// scene owns both nodes. No process-wide list, signal or idle callback.
internal static partial class Edition
{
    const string WatchGroup="hiro_ironclad_hud";
    static void WatchHud(Node host){
        if(!host.IsInGroup(WatchGroup))host.AddToGroup(WatchGroup);
    }
    static readonly Color Covered=new(1,1,1,0);
    static void Cover(Node2D layer,CanvasItem? native,string id,bool hide=false)
    {
        if(native==null||layer.HasMeta(id))return;
        if(hide){layer.SetMeta(id,native.Visible);native.Hide();}
        else {layer.SetMeta(id,native.SelfModulate);native.SelfModulate=Covered;}
    }
    static void RestorePart(Node2D layer,CanvasItem? native,string id,bool hidden=false)
    {
        if(native==null||!layer.HasMeta(id))return;
        using var kept=layer.GetMeta(id);
        // If another skin or the game has since changed it, preserve its value.
        if(hidden){if(!native.Visible)native.Visible=kept.AsBool();}
        else if(native.SelfModulate==Covered)native.SelfModulate=kept.AsColor();
    }
    static void CoverGem(Node2D layer,TextureRect gem,Texture2D replacement)
    {
        if(!layer.HasMeta("expand")){
            if(gem.Texture is {} texture)layer.SetMeta("source",texture);
            layer.SetMeta("expand",(int)gem.ExpandMode);
            layer.SetMeta("fit",(int)gem.StretchMode);
            layer.SetMeta("filter",(int)gem.TextureFilter);
        }else if(gem.Texture!=replacement)return;
        gem.ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize;
        gem.StretchMode=TextureRect.StretchModeEnum.KeepAspectCentered;
        gem.Texture=replacement;
        gem.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
    }
    static void RestoreGem(Node2D layer,TextureRect? gem)
    {
        if(gem==null||!layer.HasMeta("expand")||shield==null||gem.Texture!=shield)return;
        gem.Texture=layer.HasMeta("source")?layer.GetMeta("source").AsGodotObject() as Texture2D:null;
        if(gem.ExpandMode==TextureRect.ExpandModeEnum.IgnoreSize)
            gem.ExpandMode=(TextureRect.ExpandModeEnum)layer.GetMeta("expand").AsInt32();
        if(gem.StretchMode==TextureRect.StretchModeEnum.KeepAspectCentered)
            gem.StretchMode=(TextureRect.StretchModeEnum)layer.GetMeta("fit").AsInt32();
        if(gem.TextureFilter==CanvasItem.TextureFilterEnum.LinearWithMipmaps)
            gem.TextureFilter=(CanvasItem.TextureFilterEnum)layer.GetMeta("filter").AsInt32();
    }
    static void Unmount(Node node,string path,Action<Node2D>? restore=null)
    {
        if(node.GetNodeOrNull<Node2D>(path) is not {} layer||!layer.HasMeta("hiro_duet"))return;
        restore?.Invoke(layer);
        layer.ProcessMode=Node.ProcessModeEnum.Disabled;
        layer.GetParent()?.RemoveChild(layer);layer.QueueFree();
    }
    static void Retheme(PowerVisualSettings before)
    {
        var now=Opt;
        if(before.EnableEnergyClock==now.EnableEnergyClock&&before.EnableSealButton==now.EnableSealButton&&
            before.EnableCrystalHealth==now.EnableCrystalHealth&&before.EnableRoseRoute==now.EnableRoseRoute)return;
        if(Engine.GetMainLoop() is not SceneTree tree)return;
        foreach(var node in tree.GetNodesInGroup(WatchGroup)){
            if(!GodotObject.IsInstanceValid(node)||node.IsQueuedForDeletion()||!node.IsInsideTree())continue;
            Duet.Try("combat UI",()=>{
                switch(node){
                    case NEnergyCounter counter when before.EnableEnergyClock!=now.EnableEnergyClock:
                        if(!now.EnableEnergyClock)Unmount(counter,"Hiro_dial",x=>{
                            RestorePart(x,counter.GetNodeOrNull<CanvasItem>("%Layers"),"disc",true);
                            RestorePart(x,counter.GetNodeOrNull<CanvasItem>("%EnergyVfxBack"),"back",true);
                            RestorePart(x,counter.GetNodeOrNull<CanvasItem>("%EnergyVfxFront"),"front",true);
                        });
                        else if(AccessTools.Field(typeof(NEnergyCounter),"_player")?.GetValue(counter) is Player p)Energy(counter,p);
                        break;
                    case NEndTurnButton button when before.EnableSealButton!=now.EnableSealButton:
                        if(!now.EnableSealButton)Unmount(button,"Visuals/Hiro_seal",x=>{
                            foreach(var id in new[]{"Image","Glow","GlowVfx"})RestorePart(x,button.GetNodeOrNull<CanvasItem>("Visuals/"+id),id);
                        });
                        else if(AccessTools.Field(typeof(NEndTurnButton),"_combatState")?.GetValue(button) is CombatState state)Seal(button,state);
                        break;
                    case NHealthBar bar when before.EnableCrystalHealth!=now.EnableCrystalHealth:
                        if(!now.EnableCrystalHealth)Unmount(bar,"%HpBarContainer/Hiro_vines",x=>
                            RestoreGem(x,bar.GetNodeOrNull<TextureRect>("%BlockContainer/BlockIcon")));
                        else if(AccessTools.Field(typeof(NHealthBar),"_creature")?.GetValue(bar) is Creature c)Frame(bar,c);
                        break;
                    case NMapScreen map when before.EnableRoseRoute!=now.EnableRoseRoute:
                        if(!now.EnableRoseRoute){
                            Unmount(map,"TheMap/MapMarker/Hiro_stamp",x=>RestorePart(x,x.GetParent() as CanvasItem,"marker"));
                            Unmount(map,"TheMap/Paths/Hiro_ink");
                        }else Route(map);
                        break;
                }
            });
        }
    }
}
