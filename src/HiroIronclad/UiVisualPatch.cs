using System.Reflection;
using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Screens.CharacterSelect;

namespace HiroIronclad;

internal static class UiVisualAssets
{
    internal const string BackgroundPath = "res://HiroIronclad/ui/selection_background.tscn";
    private static CompressedTexture2D? _topIcon, _topOutline, _portrait;
    // AssetCache explicitly Disposes evicted managed resources at run/menu
    // boundaries. Own these small textures instead of retaining its wrappers.
    internal static Texture2D TopIcon => GetOwnedTexture(ref _topIcon,"top_icon");
    internal static Texture2D TopOutline => GetOwnedTexture(ref _topOutline,"top_icon_outline");
    internal static CompressedTexture2D Portrait => GetOwnedTexture(ref _portrait,"select_portrait");
    internal static bool Ready;

    private static CompressedTexture2D GetOwnedTexture(ref CompressedTexture2D? cached,string name)
    {
        if(GodotObject.IsInstanceValid(cached))return cached!;
        var fresh=new CompressedTexture2D();
        if(fresh.Load("res://HiroIronclad/ui/"+name+".ctex")!=Error.Ok)
        {
            fresh.Dispose();
            throw new InvalidDataException("Cannot load Hiro UI texture: "+name);
        }
        cached=fresh;
        return fresh;
    }

    private static CompressedTexture2D RefreshOriginalTexture(string originalPath, string replacement)
    {
        // Mutate an already-cached texture in place so the game's preload cache
        // and other UI readers cannot retain a stale Ironclad image.
        var texture=ResourceLoader.Load<CompressedTexture2D>(originalPath)
            ?? throw new FileNotFoundException(originalPath);
        if(texture.Load("res://HiroIronclad/ui/"+replacement+".ctex")!=Error.Ok)
            throw new InvalidDataException("Cannot refresh original portrait resource: "+originalPath);
        return texture;
    }

    internal static void Initialize()
    {
        _ = RefreshOriginalTexture("res://images/ui/top_panel/character_icon_ironclad.png","top_icon");
        _ = RefreshOriginalTexture("res://images/ui/top_panel/character_icon_ironclad_outline.png","top_icon_outline");
        _ = RefreshOriginalTexture("res://images/packed/character_select/char_select_ironclad.png","select_portrait");
        _ = TopIcon; _ = TopOutline; _ = Portrait;
        _ = ResourceLoader.Load<PackedScene>(BackgroundPath)
            ?? throw new FileNotFoundException("Missing Hiro selection scene.");
        _ = ResourceLoader.Load<PackedScene>("res://scenes/screens/char_select/char_select_bg_ironclad.tscn",null,ResourceLoader.CacheMode.Replace)
            ?? throw new FileNotFoundException("Cannot refresh canonical Ironclad selection scene.");
        Ready = true;
        GD.Print("[HiroIronclad] HUD portrait, selection portrait and throne background loaded.");
    }
}

[HarmonyPatch(typeof(NCharacterSelectButton), nameof(NCharacterSelectButton.Init))]
[HarmonyPriority(Priority.Last)]
internal static class SelectionButtonTexturePatch
{
    private static void Postfix(NCharacterSelectButton __instance, CharacterModel character)
    {
        if(character is not Ironclad || !UiVisualAssets.Ready || __instance.IsLocked)return;
        try
        {
            var icon=__instance.GetNodeOrNull<TextureRect>("%Icon");
            if(icon==null)return;
            var portrait=UiVisualAssets.Portrait;
            icon.Texture=portrait;
            var additive=__instance.GetNodeOrNull<TextureRect>("%IconAdd");
            if(additive!=null)additive.Texture=portrait;
            GD.Print("[HiroIronclad] Selection button texture assigned directly to Hiro portrait.");
        }
        catch(Exception error)
        {
            // A cosmetic failure must not abort InitCharacterButtons and leave
            // the native random button/lobby uninitialized on the next run.
            GD.PushWarning("[HiroIronclad] Selection portrait retained original: "+error.Message);
        }
    }
}

[HarmonyPatch(typeof(CharacterModel), "get_IconTexture")]
internal static class HudPortraitPatch
{
    private static bool Prefix(CharacterModel __instance, ref Texture2D __result)
    {
        if (__instance is not Ironclad || !UiVisualAssets.Ready) return true;
        __result = UiVisualAssets.TopIcon;
        return false;
    }
}

[HarmonyPatch(typeof(CharacterModel), "get_IconOutlineTexture")]
internal static class HudPortraitOutlinePatch
{
    private static bool Prefix(CharacterModel __instance, ref Texture2D __result)
    {
        if (__instance is not Ironclad || !UiVisualAssets.Ready) return true;
        __result = UiVisualAssets.TopOutline;
        return false;
    }
}

// The top bar also requests the original icon scene, so replace its real
// TextureRect image while retaining the native frame and ascension badge.
[HarmonyPatch(typeof(CharacterModel), "get_Icon")]
internal static class HudPortraitControlPatch
{
    private static void Postfix(CharacterModel __instance, Control __result)
    {
        if (__instance is Ironclad && UiVisualAssets.Ready && __result is TextureRect rect)
            rect.Texture = UiVisualAssets.TopIcon;
    }
}

[HarmonyPatch(typeof(CharacterModel), "get_CharacterSelectIcon")]
internal static class SelectionPortraitPatch
{
    private static bool Prefix(CharacterModel __instance, ref CompressedTexture2D __result)
    {
        if (__instance is not Ironclad || !UiVisualAssets.Ready) return true;
        __result = UiVisualAssets.Portrait;
        return false;
    }
}

[HarmonyPatch(typeof(CharacterModel), "get_CharacterSelectBg")]
internal static class SelectionBackgroundPatch
{
    private static bool Prefix(CharacterModel __instance, ref string __result)
    {
        if (__instance is not Ironclad || !UiVisualAssets.Ready) return true;
        __result = UiVisualAssets.BackgroundPath;
        return false;
    }
}

[HarmonyPatch(typeof(NCharacterSelectScreen), nameof(NCharacterSelectScreen.SelectCharacter))]
internal static class SelectionLayoutPatch
{
    private static readonly ConditionalWeakTable<NCharacterSelectScreen, SelectionLayout> Layouts = new();
    private static void Prefix(NCharacterSelectScreen __instance, NCharacterSelectButton charSelectButton)
    {
        if (!UiVisualAssets.Ready) return;
        try
        {
            Layouts.GetValue(__instance, screen => new SelectionLayout(screen)).Apply(
                charSelectButton.Character is Ironclad && !charSelectButton.IsLocked && !charSelectButton.IsRandom);
        }
        catch (Exception error) { GD.PushWarning("[HiroIronclad] Selection layout retained: " + error.Message); }
    }
}

internal sealed class SelectionLayout
{
    private static readonly FieldInfo InfoTween = AccessTools.Field(typeof(NCharacterSelectScreen), "_infoPanelTween");
    private static readonly FieldInfo FinalPosition = AccessTools.Field(typeof(NCharacterSelectScreen), "_infoPanelPosFinalVal");
    private static readonly FieldInfo AscensionTween = AccessTools.Field(typeof(NAscensionPanel), "_tween");
    private readonly NCharacterSelectScreen _screen;
    private readonly Control _info, _row, _strip, _ascension;
    private readonly (Vector4 Offsets, Vector2 Scale) _savedInfo, _savedRow, _savedAscension;
    private bool _hiro, _pending, _disposed;

    private static (Vector4, Vector2) Capture(Control c)
        => (new Vector4(c.OffsetLeft,c.OffsetTop,c.OffsetRight,c.OffsetBottom),c.Scale);

    private static void Restore(Control c, (Vector4 Offsets, Vector2 Scale) snapshot)
    {
        c.Scale=snapshot.Scale;
        c.OffsetLeft=snapshot.Offsets.X;c.OffsetTop=snapshot.Offsets.Y;
        c.OffsetRight=snapshot.Offsets.Z;c.OffsetBottom=snapshot.Offsets.W;
    }

    internal SelectionLayout(NCharacterSelectScreen screen)
    {
        _screen=screen;
        _info=screen.GetNode<Control>("InfoPanel");
        _row=screen.GetNode<Control>("CharSelectButtons");
        _strip=_row.GetNode<Control>("ButtonContainer");
        _ascension=screen.GetNode<Control>("%AscensionPanel");
        // Capture the settled target instead of a midway slide-in position.
        if(InfoTween.GetValue(screen) is Tween tween)
        {
            tween.Kill();
            _info.Position=(Vector2)FinalPosition.GetValue(screen)!;
            InfoTween.SetValue(screen,null);
        }
        _savedInfo=Capture(_info);_savedRow=Capture(_row);_savedAscension=Capture(_ascension);
        screen.Resized+=OnResize;
        _strip.Resized+=RequestRowFit;
        _strip.ChildOrderChanged+=RequestRowFit;
        screen.TreeExiting+=Detach;
    }

    private void Detach()
    {
        _disposed=true;
        if(GodotObject.IsInstanceValid(_strip)){
            _strip.Resized-=RequestRowFit;
            _strip.ChildOrderChanged-=RequestRowFit;
        }
        _screen.Resized-=OnResize;
        _screen.TreeExiting-=Detach;
    }

    internal void Apply(bool hiro)
    {
        if(_disposed || !hiro && !_hiro)return;
        (InfoTween.GetValue(_screen) as Tween)?.Kill();
        InfoTween.SetValue(_screen,null);
        (AscensionTween.GetValue(_ascension) as Tween)?.Kill();
        AscensionTween.SetValue(_ascension,null);
        // On an in-flight resize the original alpha tween may be halfway in.
        _ascension.Modulate=new Color(_ascension.Modulate,1f);
        _hiro=hiro;
        if(hiro)Place();
        else
        {
            Restore(_info,_savedInfo);Restore(_row,_savedRow);Restore(_ascension,_savedAscension);
        }
        FinalPosition.SetValue(_screen,_info.Position);
    }

    private void OnResize()
    {
        if(_hiro)Apply(true);
    }

    // Canvas containers run a deferred sort. Measure once more after that
    // sort, never polling or writing to the contents' X scroll position.
    private void RequestRowFit()
    {
        if(!_hiro || _disposed || _pending)return;
        _pending=true;
        Callable.From(() => {
            _pending=false;
            if(_disposed || !_hiro || !GodotObject.IsInstanceValid(_strip) ||
               !GodotObject.IsInstanceValid(_screen) || !_screen.IsInsideTree())return;
            try { PlaceButtons(_screen.Size); }
            catch(Exception error) { GD.PushWarning("[HiroIronclad] Button fit: "+error.Message); }
        }).CallDeferred();
    }

    private void PlaceButtons(Vector2 size)
    {
        if(size.X<1 || size.Y<1)return;
        // The vanilla parent is a 40x40 bottom marker and its HBox extends
        // upwards. BaseLib/RitsuLib replace it with a 928x200 clipped viewport
        // whose buttons begin *below* the top. Actual tile geometry works for
        // both, including a hidden random button and Focus' temporary 1.1x.
        var buttons=_strip.GetChildren().OfType<Control>().Where(n=>n.Visible && n.Size.X>1 && n.Size.Y>1).ToArray();
        if(buttons.Length==0)return;
        var area=new Rect2(buttons[0].Position,buttons[0].Size);
        foreach(var button in buttons.Skip(1))
            area=area.Merge(new Rect2(button.Position,button.Size));
        area=_strip.GetTransform()*area;
        if (_row.ClipContents || _row.Size.Y>=area.Size.Y) {
            // Long rosters have separate scroll arrows aligned to the unscaled
            // viewport. Leave their geometry and input to the scrolling mod.
            if(area.Size.X>_row.Size.X+1 || buttons.Length>8) {
                Restore(_row,_savedRow);
                return;
            }
            area=new Rect2(Vector2.Zero,_row.Size);
        }
        float layoutWidth=Mathf.Min(size.X,1.78f*size.Y);
        float center=size.X*.25f;
        float scale=Mathf.Min(.84f,Mathf.Min(.384f*layoutWidth/Mathf.Max(1,area.Size.X),.151f*size.Y/Mathf.Max(1,area.Size.Y)));
        _row.Scale=new Vector2(scale,scale);
        var bounds=_row.GetTransform()*area;
        float bottomMargin=_row.Size.Y>=area.Size.Y ? 22f : 42f;
        var goal=new Vector2(center-.5f*bounds.Size.X,size.Y-bottomMargin-bounds.Size.Y);
        _row.Position+=(goal.Round()-bounds.Position);
    }

    private void Place()
    {
        Vector2 size=_screen.Size;
        if(size.X<1 || size.Y<1)return;
        float k=Mathf.Min(1f,Mathf.Min(size.X/1920f,size.Y/1080f));
        float left=Mathf.Round(size.X*.10f);
        _info.Scale=Vector2.One*(.90f*k);
        _info.Position=new Vector2(left,Mathf.Round(size.Y*.19f));
        _ascension.Scale=Vector2.One*(.78f*k);
        _ascension.Position=new Vector2(Mathf.Round(size.X*.0875f),Mathf.Round(Mathf.Min(size.Y*.535f,_info.Position.Y+(_info.Size.Y*.90f+10f)*k)));
        PlaceButtons(size);
        RequestRowFit();
    }
}
