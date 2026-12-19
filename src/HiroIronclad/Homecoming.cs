using System.IO;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Screens.GameOverScreen;
using MegaCrit.Sts2.Core.Runs;

namespace HiroIronclad;

internal static partial class Duet
{
    internal static void Homecoming(NGameOverScreen view,RunHistory history,Player local)
    {
        if(history.WasAbandoned||local.Character is not Ironclad||
           local.RunState.Players.Count!=1||view.HasNode("HiroHomecoming"))return;
        var wish=history.Win&&Settings.EnablePromiseEnding&&Edition.Returned(history.Seed,history.StartTime);
        if(history.Win?!Settings.EnableHomecoming:!Settings.EnableRainEnding)return;
        var scene=history.Win?(wish?"promise":"home"):"rain";
        var path=scene=="home"?Path.Combine(root,"homeward.png"):Edition.Asset(scene+".png");
        if(history.Win&&!File.Exists(path)){scene="home";path=Path.Combine(root,"homeward.png");}
        if(!File.Exists(path))return;
        var front=view.GetNode<Control>("%Ui");
        Node ancestor=front;
        while(ancestor.GetParent()!=view)ancestor=ancestor.GetParent();
        // Never replace a native banner, victory amount, unlock screen or button.
        using var png=new Image();
        if(png.Load(path)!=Error.Ok||png.IsEmpty())return;
        png.GenerateMipmaps();
        var stage=new Control{Name="HiroHomecoming",MouseFilter=Control.MouseFilterEnum.Ignore,FocusMode=Control.FocusModeEnum.None};
        try{
            var photo=new TextureRect{Name="FirstLight",Texture=ImageTexture.CreateFromImage(png),
                MouseFilter=Control.MouseFilterEnum.Ignore,ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
                StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered,
                TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps};
            var motes=Settings.EnableAmbientEffects?NewLayer("HiroSpring"):null;
            stage.Modulate=new Color(1,1,1,0);
            view.AddChild(stage);
            view.MoveChild(stage,ancestor.GetIndex());
            stage.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
            if(scene=="rain"){
                stage.AnchorRight=1.087f;stage.AnchorTop=-.0435f;stage.AnchorBottom=1.0435f;
            }
            stage.AddChild(photo);photo.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
            if(motes!=null)stage.AddChild(motes);
            stage.SetMeta("hiro_ending",scene);
            if(scene=="home")motes?.Call("first_light");
            else motes?.Call("chapter",scene,Settings.EffectTier);
            // Godot reparents the room's characters into the screen, *above* its backstop.
            // Fade that presentation group only. Don't touch any gameplay actors.
            var reveal=stage.CreateTween().SetParallel().SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
            reveal.TweenProperty(stage,"modulate:a",1f,1.1).SetDelay(.32);
            if(view.GetNodeOrNull<Control>("%CreatureContainer") is {} figures)
                reveal.TweenProperty(figures,"modulate:a",0f,.69).SetDelay(.24);
            GD.Print("[Duet] Epilogue "+scene+" under native banner.");
        }catch{stage.QueueFree();throw;}
    }
}

[HarmonyPatch(typeof(NGameOverScreen),nameof(NGameOverScreen.AfterOverlayOpened))]
internal static class OnVictoryOverlay
{
    static void Postfix(NGameOverScreen __instance,RunHistory ____history,Player ____localPlayer)
        =>Duet.Try("epilogue",()=>Duet.Homecoming(__instance,____history,____localPlayer));
}
[HarmonyPatch(typeof(NGameOverScreen),"OpenSummaryScreen")]
internal static class OnStatsOverlay
{
    static void Prefix(NGameOverScreen __instance)
        =>Duet.Try("summary",()=>{
            if(__instance.GetNodeOrNull<Control>("HiroHomecoming") is {} panel)
                foreach(var child in panel.GetChildren())
                    if(child is CanvasItem ink)
                        ink.CreateTween().TweenProperty(ink,"modulate:a",.25f,.46).SetTrans(Tween.TransitionType.Sine);
        });
}
