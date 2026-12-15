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
    private static ImageTexture? frontispiece;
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
    static PowerVisualSettings Decode(string text)
    {
        var s=JsonSerializer.Deserialize<PowerVisualSettings>(text)??throw new InvalidDataException("空设置");
        s.Validate();
        return s;
    }
    static void SaveFolio(PowerVisualSettings values){
        var fresh=JsonSerializer.SerializeToNode(values)!.AsObject();
        string? old=UserFiles.ReadPreferences();
        if(old!=null) {
            try {
                var prior=JsonNode.Parse(old)?.AsObject();
                if(prior!=null)foreach(var pair in prior)
                    if(!fresh.ContainsKey(pair.Key))fresh.Add(pair.Key,pair.Value?.DeepClone());
            } catch(Exception ex) when(ex is JsonException or InvalidOperationException) {
                GD.PushWarning("[HiroIronclad] Broken preferences kept as previous copy.");
            }
        }
        var encoded=fresh.ToJsonString(new JsonSerializerOptions{WriteIndented=true})+"\n";
        Decode(encoded);
        UserFiles.Commit(encoded,old);
        PowerVisualSystem.Settings=values;
        Duet.Try("music preferences",RefreshScore);
        if(TitleRoot?.TryGetTarget(out var title)==true&&GodotObject.IsInstanceValid(title)&&title.IsInsideTree())
            Duet.Try("theme",()=>Wallpaper(title));
        GD.Print("[Reprise] Saved visual settings • tier "+values.EffectTier);
    }
    public static void OpenFolio()
    {
        var page=NewLeaf("HiroBook")??throw new InvalidOperationException("Settings are unavailable.");
        try{
            page.Connect("write_book",Callable.From<string,int>((raw,level)=>{
                try{
                    if(level==5){page.Call("assign_draft",JsonSerializer.Serialize(new PowerVisualSettings()),"已载入默认设置，保存后生效");return;}
                    var next=Decode(raw);
                    if(level is >=0 and <=3){
                        next.Preset(level);
                        page.Call("assign_draft",JsonSerializer.Serialize(next),"已调整特效设置，音乐、卡图与界面保持不变");
                        return;
                    }
                    SaveFolio(next);
                    ClosePage("HiroBook");
                }catch(Exception ex){
                    GD.PushWarning("[Reprise] Settings unchanged • "+ex.Message);
                    page.Call("warn_user","未保存，请检查设置文件或目录写入权限");
                }
            }));
            frontispiece??=Texture("menu");
            page.Call("show_book",JsonSerializer.Serialize(Opt),(Variant)frontispiece!);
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
