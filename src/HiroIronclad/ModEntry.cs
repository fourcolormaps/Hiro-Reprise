using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Combat;
using System.Reflection;

namespace HiroIronclad;

/// <summary>
/// Local 03B playtest. The merged battle export is Spine 4.2.43.
/// This bridge requires a separately converted 4.2.43 skeleton in runtime/.
/// Converted runtime checked in an isolated engine scene; combat testing is separate.
/// </summary>
[ModInitializer(nameof(Initialize))]
public static class ModEntry
{
    private static Resource? _skeletonData;
    internal static Resource? HeroRig=>_skeletonData;
    private static readonly string ModDirectory = Path.GetDirectoryName(typeof(ModEntry).Assembly.Location)!;
    private static readonly string[] RequiredClips =
        ["idle_loop", "low_health_loop", "critical_health_loop", "relaxed_loop", "attack", "attack_heavy", "cast", "hurt", "die",
         "duet_mend", "duet_mend_low", "duet_mend_critical", "n1_cast", "n1_hurt", "reprise_listen", "reprise_exhale", "reprise_ribbon",
         "n1_raise", "n1_guard", "n1_lower", "hiro_strike", "hiro_pair", "hiro_pair_return", "hiro_n1_instant_pair",
         "hiro_ash", "hiro_howl", "hiro_skill_havoc", "hiro_skill_cascade", "hiro_bash", "hiro_skill_guard", "hiro_step_skill_guard",
         "duet_parry", "duet_break_guard", "duet_stagger", "duet_guard_stagger", "aster_stagger", "aster_stagger_ash", "aster_stagger_heavy", .. AsterCuts.Required, .. AsterNames.RepriseRequired];

    private static bool _initialized;
    public static void Initialize()
    {
        try
        {
            // Validate ALL resources before installing a presentation patch.
            // A source-only or incomplete installation leaves the game untouched.
            if(_initialized)return;
            string runtime=Path.Combine(ModDirectory,"runtime");
            PowerVisualSystem.LoadSettings();
            bool shop=SocialVisualAssets.CanShare(runtime);
            if(shop){
                try{_skeletonData=LoadConvertedRuntime(runtime,market:true);}
                catch(Exception ex){
                    GD.PushWarning("[HiroIronclad] Optional merchant atlas skipped. "+ex.Message);
                    shop=false;
                }
            }
            _skeletonData??=LoadConvertedRuntime(runtime);
            // The combat rig remains usable if a purely decorative entry
            // in the PCK is damaged. Each optional class is patched separately.
            Duet.Try("portrait resources",UiVisualAssets.Initialize);
            SocialVisualAssets.Initialize(runtime,shop);
            Duet.Initialize(ModDirectory);
            Duet.Try("card renderers",()=>SignatureEffects.Init());
            var visuals=new Harmony("local.hiro.ironclad.visuals");
            foreach(var type in typeof(ModEntry).Assembly.GetTypes()
                .Where(t=>t.IsDefined(typeof(HarmonyPatch),false))){
                try{visuals.CreateClassProcessor(type).Patch();}
                catch(Exception error){
                    GD.PushWarning("[HiroIronclad] Skipping visual hook "+type.Name+": "+error.GetBaseException().Message);
                }
            }
            ExtraSelections.Attach(visuals);
            _initialized=true;
            FirstCast.Prepare(PowerVisualSystem.Settings);
            Duet.Try("contrast",()=>NativeContrast.Attach(visuals));
            Duet.Try("mod settings shortcut",()=>ModShortcut.Attach(visuals));
            Duet.Try("relic thumbnails",RelicThumbnails.Attach);
            Duet.HookCards();
            Callable.From(Duet.HookCards).CallDeferred();
            GD.Print("[HiroIronclad] 03B Aster 2.0.1 / 3 forms, 90 card effects, 48 dedicated moves and four shared moves ready. Native animator retained.");
            GD.Print("[HiroIronclad] Skill/Power card cast trigger enabled for Hiro visuals.");
            GD.Print("[HiroIronclad] Health visual hooks enabled: 25% fatigue / 10% critical.");
        }
        catch (Exception error)
        {
            _skeletonData = null;
            GD.PushWarning("[HiroIronclad] Original appearance retained: " + error.Message);
        }
    }

    private static Resource CreateNativeResource(string nativeClass)
    {
        using var value=ClassDB.Instantiate(nativeClass);
        return value.AsGodotObject() as Resource
            ?? throw new InvalidOperationException("Native Spine class unavailable: " + nativeClass);
    }

    internal static Resource LoadConvertedRuntime(string directory, string stem = "Hiro", string[]? requiredClips = null,bool market=false)
    {
        string atlasPath = Path.Combine(directory, (market?"Market":stem) + ".atlas").Replace('\\', '/');
        string skelPath = Path.Combine(directory, stem + ".skel").Replace('\\', '/');
        string jsonPath = Path.Combine(directory, stem + ".spine-json").Replace('\\', '/');
        string skeletonPath = File.Exists(skelPath) ? skelPath : jsonPath;
        if (!File.Exists(skeletonPath) || !File.Exists(atlasPath))
            throw new FileNotFoundException(!File.Exists(atlasPath)?$"Missing {Path.GetFileName(atlasPath)}.":$"Missing {stem}.skel or {stem}.spine-json.");
        using var atlas = CreateNativeResource("SpineAtlasResource");
        if (atlas.Call("load_from_atlas_file", atlasPath).AsInt32() != (int)Error.Ok)
            throw new InvalidDataException($"Cannot read {Path.GetFileName(atlasPath)}.");
        using var pages=atlas.Call("get_textures");
        using var textures = pages.AsGodotArray();
        if (textures.Count == 0)throw new InvalidDataException("Empty texture atlas.");
        for(int i=0;i<textures.Count;i++){
            using var value=textures[i];
            if(value.AsGodotObject() is not Texture2D)throw new InvalidDataException("Atlas texture page loading failed.");
        }
        if(stem=="Hiro" && requiredClips==null)
        {
            if(textures.Count!=(market?18:17))throw new InvalidDataException("Incomplete 03B atlas.");
            int mip=0;
            // The first four pages belong to the existing forms and last stand.
            for(int i=4;i<textures.Count;i++)
            {
                if(textures[i].AsGodotObject() is not ImageTexture page)continue;
                using var image=page.GetImage();
                if(image==null||image.IsEmpty())continue;
                if(!image.HasMipmaps()){
                    image.FixAlphaEdges();
                    if(image.GenerateMipmaps()!=Error.Ok)continue;
                    page.SetImage(image);
                }
                mip++;
            }
            GD.Print($"[HiroIronclad] 03B atlas verified, mipmaps {mip}/{textures.Count-4}.");
        }
        // Pages on a private guest atlas have no managed consumer. The atlas
        // and currently visible sprites hold their own native Ref<Texture2D>.
        if(stem=="Ema"){
            for(int i=0;i<textures.Count;i++){
                using var value=textures[i];
                if(value.AsGodotObject() is ImageTexture owned)owned.Dispose();
            }
        }
        if(market)SocialVisualAssets.TryLoadMarket(directory,atlas);
        return LoadBoundSkeleton(skeletonPath,atlas,requiredClips);
    }
    internal static Resource LoadBoundSkeleton(string skeletonPath,Resource atlas,string[]? requiredClips)
    {
        if(!File.Exists(skeletonPath))throw new FileNotFoundException(Path.GetFileName(skeletonPath));
        using var skeleton = CreateNativeResource("SpineSkeletonFileResource");
        if (skeleton.Call("load_from_file", skeletonPath).AsInt32() != (int)Error.Ok)
            throw new InvalidDataException("Spine rejected the skeleton file; do not rename a 3.8 file as 4.2.");
        var data = CreateNativeResource("SpineSkeletonDataResource");
        using var atlasRef=(Variant)atlas;
        using var skeletonRef=(Variant)skeleton;
        data.Call("set_atlas_res", atlasRef);
        data.Call("set_skeleton_file_res", skeletonRef);
        data.Call("set_default_mix", .05f);
        if (!data.Call("is_skeleton_data_loaded").AsBool())
            throw new InvalidDataException("Spine could not assemble skeleton and atlas.");
        if (data.Call("get_version").AsString() != "4.2.43")
            throw new InvalidDataException("This development build expects an actual 4.2.43 export.");
        foreach (string clip in requiredClips ?? RequiredClips){
            using var value=data.Call("find_animation",clip);
            var found=value.AsGodotObject();
            if(found==null)throw new InvalidDataException("Missing native animation: " + clip);
            if(found is RefCounted managed)managed.Dispose();
        }
        return data;
    }

    internal static void ReplaceBattleVisual(NCreatureVisuals visuals)
    {
        if (_skeletonData == null || visuals.IsInsideTree()) return;
        Node2D? spine = visuals.GetNodeOrNull<Node2D>("Visuals");
        if (spine?.GetClass() != "SpineSprite") return;
        // Replace before _Ready so NCreatureVisuals and the original animator bind
        // directly to the new skeleton. No parallel animation/state machine.
        spine.Set("skeleton_data_res", _skeletonData);
        spine.Position = new Vector2(5, 0); // New rig uses the feet as origin.
        spine.Scale = new Vector2(.3025f, .3025f); // 10% larger, same feet-origin placement.
        spine.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
        spine.SetMeta("hiro_ironclad_skin", true);
        // Do not add screenshot observers or per-animation disk logging here.
        // Synchronous PNG encoding on the main thread caused measured hit stalls.
        GD.Print("[HiroIronclad] Ironclad visual replaced; scale=" + spine.Scale);
    }
}

[HarmonyPatch(typeof(CharacterModel), nameof(CharacterModel.CreateVisuals))]
[HarmonyPriority(Priority.Last)]
internal static class BattleVisualPatch
{
    private static void Postfix(CharacterModel __instance, NCreatureVisuals __result)
    {
        if (__instance is not Ironclad || __result == null) return;
        try { ModEntry.ReplaceBattleVisual(__result); }
        catch (Exception error) { GD.PushWarning("[HiroIronclad] Visual replacement failed: " + error.Message); }
    }
}

// Substitute the authored track-2 eye glint only on a bound Hiro sprite.
[HarmonyPatch]
internal static class OriginalEyeFirePatch
{
    private static MethodBase TargetMethod() => AccessTools.Method(
        "MegaCrit.Sts2.Core.Nodes.Vfx.NIroncladVfx:OnCastEyes")
        ?? throw new MissingMethodException("NIroncladVfx.OnCastEyes");
    private static bool Prefix(Node __instance)
    {
        if(__instance.GetParent() is not Node2D sprite || !sprite.HasMeta("hiro_ironclad_skin"))return true;
        Duet.Try("eye glint",()=>PowerVisualSystem.CastGlint(sprite));
        return false;
    }
}
