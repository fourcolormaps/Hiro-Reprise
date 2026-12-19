using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.CommonUi;
using MegaCrit.Sts2.Core.Nodes.Screens.MainMenu;
using MegaCrit.Sts2.Core.Nodes.Screens.PauseMenu;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text;

namespace HiroIronclad;

internal static partial class Edition
{
    private static GDScript? template;
    internal static Control? NewPage(string id)
    {
        template??=SignatureEffects.LoadScript("Folio");
        if(template?.New().AsGodotObject() is not Control page)return null;
        page.Name=id;page.ProcessMode=Node.ProcessModeEnum.Always;
        return page;
    }
    internal static void Bookmark(Control source,bool pause)
    {
        if(source.HasNode("HiroEntry"))return;
        var mount=NewPage("HiroEntry");
        if(mount==null)return;
        try{
            source.AddChild(mount);
            var gate=pause?source:source.GetNodeOrNull<Control>("MainMenuTextButtons");
            mount.Connect("read_book",Callable.From(()=>Duet.Try("settings",()=>OpenFolio())));
            mount.Connect("album",Callable.From(()=>Duet.Try("album",()=>ShowAlbum("recall"))));
            mount.Call("bookmark",gate??source,pause,(Variant)Duet.Icon!);
        }catch{mount.QueueFree();throw;}
    }
    internal static void ClosePage(string id)
    {
        if(NGame.Instance?.GetNodeOrNull<CanvasLayer>(id) is {} old){
            var page=old.GetNodeOrNull<Control>("Page");
            if(id=="HiroBook"&&page!=null&&page.HasMethod("flush_book"))page.Call("flush_book");
            old.Visible=false;old.GetParent()?.RemoveChild(old);old.QueueFree();
        }
    }
    internal static Control? NewLeaf(string id)
    {
        if(NGame.Instance is not {} game)return null;
        ClosePage("HiroTheater");
        ClosePage("HiroBook");
        var page=NewPage("Page");
        if(page==null)return null;
        var paper=new CanvasLayer{Name=id,Layer=123,ProcessMode=Node.ProcessModeEnum.Always};
        game.AddChild(paper);
        paper.AddChild(page);
        // Block card shortcuts and the native Back binding until this sheet exits.
        NHotkeyManager.Instance?.AddBlockingScreen(page);
        page.TreeExiting+=()=>NHotkeyManager.Instance?.RemoveBlockingScreen(page);
        page.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
        page.Connect("fold",Callable.From(()=>{if(GodotObject.IsInstanceValid(paper)&&paper.IsInsideTree())ClosePage(id);}));
        return page;
    }
    static PowerVisualSettings Decode(string text)=>PowerVisualSettings.Read(text,true);
    static void SaveFolio(PowerVisualSettings values){
        var fresh=JsonSerializer.SerializeToNode(values)!.AsObject();
        string? old=UserFiles.ReadPreferences();
        if(old!=null) {
            try {
                var prior=JsonNode.Parse(old)?.AsObject();
                if(prior!=null)foreach(var pair in prior)
                {
                    // Retire the five per-card overrides on the next normal save.
                    // Other unknown keys may belong to newer versions and must survive.
                    if(pair.Key is "EnableTaunt" or "EnableBodySlam" or "EnableFiendFire" or "EnableBastion" or "EnablePairStrike")continue;
                    if(!fresh.ContainsKey(pair.Key))fresh.Add(pair.Key,pair.Value?.DeepClone());
                }
            } catch(Exception ex) when(ex is JsonException or InvalidOperationException or ArgumentException) {
                // JsonObject materializes member names on enumeration. Repeated
                // names can throw here even after Parse succeeded. Commit backs
                // up the original text separately before accepting new options.
                GD.PushWarning("[HiroIronclad] Malformed preferences will be kept in the damaged copy.");
            }
        }
        var encoded=fresh.ToJsonString(new JsonSerializerOptions{WriteIndented=true})+"\n";
        Decode(encoded);
        UserFiles.Commit(encoded,old);
        var previous=PowerVisualSystem.Settings;
        PowerVisualSystem.Settings=values;
        Duet.Try("refresh",()=>ApplyPreferences(previous));
        GD.Print("[Reprise] Saved visual settings • "+values.PresentationMode+" • "+values.CardArtStyle);
    }
    // Only the selected Hiro entry receives this shortcut. The game owns
    // the details panel. Clearing it or selecting a different mod removes it.
    internal static void SyncModEntry(Control host,bool active)
    {
        var old=host.GetNodeOrNull<Control>("HiroModSettings");
        if(old!=null){
            if(active)return;
            host.RemoveChild(old);old.QueueFree();
        }
        if(!active||host.GetNodeOrNull<Control>("ModDescription") is not { } panel)return;
        var page=NewPage("HiroModSettings");
        if(page==null)return;
        try{
            host.AddChild(page);
            page.Connect("read_book",Callable.From(()=>Duet.Try("mod settings",OpenFolio)));
            page.Call("mod_entry",panel);
        }catch{page.QueueFree();throw;}
    }
    public static void OpenFolio()
    {
        var page=NewLeaf("HiroBook")??throw new InvalidOperationException("Settings are unavailable.");
        try{
            page.Connect("write_book",Callable.From<string,int>((raw,level)=>{
                try{
                    var next=level switch{
                        5=>PowerVisualSettings.Profile(0),
                        >=0 and <=2=>PowerVisualSettings.Profile(level,Decode(raw)),
                        _=>Decode(raw)
                    };
                    SaveFolio(next);
                    if(level>=0)page.Call("assign_draft",JsonSerializer.Serialize(next),level==5?"已恢复完整模式和默认设置":"已应用并自动保存");
                    else page.Call("book_saved");
                }catch(Exception ex){
                    GD.PushWarning("[Reprise] Settings unchanged • "+ex.Message);
                    page.Call("warn_user","未保存，请检查设置文件或目录写入权限");
                }
            }));
            Duet.HookCards();
            if(page.HasSignal("style_sample")){
                page.Set("has_card_styles",Duet.CardControlsAvailable);
                page.Connect("style_sample",Callable.From<Control,string>((slot,style)=>
                    Duet.Try("card sample",()=>Duet.PreviewCard?.Invoke(slot,style))));
            }
            var cover=Opt.EnableRainMenu?Texture("menu"):null;
            page.Call("show_book",JsonSerializer.Serialize(Opt),(Variant)cover!);
        }catch{ClosePage("HiroBook");throw;}
    }
}
[HarmonyPatch(typeof(NMainMenu),nameof(NMainMenu._Ready))]
internal static class OpenSettingsAtTitle{
    public static void Postfix(NMainMenu __instance)=>Duet.Try("settings menu",()=>Edition.Bookmark(__instance,false));
}
[HarmonyPatch(typeof(NPauseMenu),nameof(NPauseMenu._Ready))]
internal static class OpenSettingsAtPause{
    public static void Postfix(NPauseMenu __instance)=>Duet.Try("pause settings",()=>Edition.Bookmark(__instance,true));
}
