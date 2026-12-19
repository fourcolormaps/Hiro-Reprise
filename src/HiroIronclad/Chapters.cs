using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;
using MegaCrit.Sts2.Core.Nodes.Screens.CharacterSelect;
namespace HiroIronclad;
internal static partial class Edition
{
    internal static WeakReference<NMainMenuBg>? TitleRoot;
    internal static WeakReference<NCharacterSelectScreen>? SelectRoot;
    internal static Control? Painting(Control parent,string kind,int position=-1){
        string id="HiroChapter_"+kind;
        if(parent.GetNodeOrNull<Control>(id) is {} done && !done.IsQueuedForDeletion()){
            if(done.HasNode("HiroWeather_"+kind)==Opt.EnableAmbientEffects)return done;
            parent.RemoveChild(done);done.QueueFree();
        }
        var image=Texture(kind);
        if(image==null)return null;
        var art=new TextureRect{Name=id,Texture=image,
            TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps,
            MouseFilter=Control.MouseFilterEnum.Ignore,
            ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered};
        var air=Opt.EnableAmbientEffects?Duet.NewLayer("HiroWeather_"+kind):null;
        try{
            parent.AddChild(art);
            if(position>=0&&position<parent.GetChildCount())parent.MoveChild(art,position);
            art.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.TopLeft);
            art.Size=parent.GetViewportRect().Size;
            if(air!=null){
                art.AddChild(air);
                air.Call("chapter",kind,Opt.EffectTier);
            }
            else{
                // Keep a static wallpaper for the lighter modes. The texture
                // rect follows the parent size with no per-frame canvas.
                art.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
            }
            return art;
        }catch{
            art.QueueFree();throw;
        }
    }
    internal static void Wallpaper(NMainMenuBg title){
        TitleRoot=new(title);
        var native=title.GetNodeOrNull<Control>("BgContainer");
        if(native==null)return;
        var logo=title.GetNodeOrNull<Node2D>("%Logo");
        Node? branch=logo;
        while(branch!=null&&branch.GetParent()!=title)branch=branch.GetParent();
        if(branch==native){
            // Some menu layouts keep the logo within the scenic container.
            branch=logo;
            while(branch!=null&&branch.GetParent()!=native)branch=branch.GetParent();
        }
        var cover=branch?.GetParent() as Control??title;
        if(!Opt.EnableRainMenu){
            if(cover.GetNodeOrNull<Control>("HiroChapter_menu") is {} bg){cover.RemoveChild(bg);bg.QueueFree();}
            return;
        }
        var art=Painting(cover,"menu",branch?.GetIndex()??-1);
        art?.GetNodeOrNull<Node2D>("HiroWeather_menu")?.Call("intensity",Opt.EffectTier);
    }
    internal static void Select(NCharacterSelectScreen screen,NCharacterSelectButton button){
        SelectRoot=new(screen);
        if(button.Character is not Ironclad||button.IsLocked||button.IsRandom)return;
        var box=screen.GetNodeOrNull<Control>("AnimatedBg");
        if(box==null)return;
        var throne=box.GetChildren().OfType<Control>().LastOrDefault(q=>!q.IsQueuedForDeletion()&&q.Name.ToString().EndsWith("_bg"));
        if(throne==null)return;
        if(!Opt.EnableDuoSelect)return;
        // The original background node belongs to the game's selection lifecycle.
        // The next selection, unlocked or not, disposes the extra painting with it.
        if(Painting(box,"salon") is {}){
            throne.Hide();
            throne.ProcessMode=Node.ProcessModeEnum.Disabled;
        }
    }
}
[HarmonyPatch(typeof(NMainMenuBg),nameof(NMainMenuBg._Ready))]
internal static class RainOnMenu{
    public static void Postfix(NMainMenuBg __instance)=>Duet.Try("rain menu",()=>Edition.Wallpaper(__instance));
}
[HarmonyPatch(typeof(NCharacterSelectScreen),nameof(NCharacterSelectScreen.SelectCharacter))]
internal static class TwinSelection{
    public static void Postfix(NCharacterSelectScreen __instance,NCharacterSelectButton charSelectButton)
        =>Duet.Try("pair select",()=>Edition.Select(__instance,charSelectButton));
}
