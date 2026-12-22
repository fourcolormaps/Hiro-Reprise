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
            else if(kind=="salon"){
                // With ambient effects off there is no weather node to fit the
                // painting. Match the animated framing on selection and resize.
                var viewport=parent.GetViewport();
                void Fit(){
                    if(!art.IsInsideTree()||art.IsQueuedForDeletion())return;
                    var pose=parent.GetGlobalTransformWithCanvas();
                    if(Mathf.IsZeroApprox(pose.Determinant()))return;
                    var rect=pose.AffineInverse()*viewport.GetVisibleRect();
                    // Like Together.fit_painting, trim the dark left edge on
                    // narrow screens and the lower dress on ultrawide screens.
                    var size=new Vector2(Math.Max(rect.Size.X,rect.Size.Y*1.62f),
                                         Math.Max(rect.Size.Y,rect.Size.X/1.94f));
                    art.Position=new Vector2(rect.End.X-size.X,rect.Position.Y);
                    art.Size=size;
                }
                viewport.SizeChanged+=Fit;
                parent.ItemRectChanged+=Fit;
                art.TreeExiting+=()=>{
                    if(GodotObject.IsInstanceValid(viewport))viewport.SizeChanged-=Fit;
                    if(GodotObject.IsInstanceValid(parent))parent.ItemRectChanged-=Fit;
                };
                Fit();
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
        ShowPair(box);
    }

    // Inspect the scene the game actually mounted. Dread can resolve a
    // rotating character, and a skin selector may choose a different scene.
    internal static void ShowPair(Control box){
        if(!Opt.EnableDuoSelect)return;
        var throne=box.GetChildren().OfType<Control>().LastOrDefault(q=>
            !q.IsQueuedForDeletion() && q.SceneFilePath==UiVisualAssets.BackgroundPath);
        if(throne==null)return;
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

// Both optional screens appeared after v0.111. Keep their types out of the
// assembly references so the same mod also loads on the public branch.
internal static class ExtraSelections
{
    internal static void Attach(Harmony harmony){
        var assembly=typeof(NCharacterSelectScreen).Assembly;
        foreach(var (screen,method) in new[]{
            ("Dread.NDreadScreen","SetSelectedCharacterVisuals"),
            ("Blitz.NBlitzScreen","SelectCharacter")}){
            var type=assembly.GetType("MegaCrit.Sts2.Core.Nodes.Screens."+screen);
            if(type==null)continue;
            Duet.Try(screen,()=>harmony.Patch(AccessTools.DeclaredMethod(type,method),
                postfix:new HarmonyMethod(typeof(ExtraSelections),nameof(AfterBackground))));
        }
    }

    // Keep the painting inside the native background container so Dread's
    // grayscale shader, title, controls and selection lifecycle stay intact.
    private static void AfterBackground(Control ____bgContainer)=>
        Duet.Try("paired background",()=>Edition.ShowPair(____bgContainer));
}
