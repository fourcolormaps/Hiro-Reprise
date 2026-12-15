using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.Combat;
using System.Reflection;

namespace HiroIronclad;

/// <summary>
/// Character visual integration. The authoring projects remain Spine 3.8.75.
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
        ["idle_loop", "low_health_loop", "critical_health_loop", "relaxed_loop", "attack", "attack_heavy", "cast", "hurt", "die"];

    public static void Initialize()
    {
        try
        {
            // Validate ALL resources before installing a presentation patch.
            // A source-only or incomplete installation leaves the game untouched.
            _skeletonData = LoadConvertedRuntime(Path.Combine(ModDirectory, "runtime"));
            UiVisualAssets.Initialize();
            SocialVisualAssets.Initialize(ModDirectory);
            PowerVisualSystem.LoadSettings();
            Duet.Initialize(ModDirectory);
            SignatureEffects.Init();
            new Harmony("local.hiro.ironclad.visuals").PatchAll(typeof(ModEntry).Assembly);
            Duet.HookCards();
            Callable.From(Duet.HookCards).CallDeferred();
            GD.Print("[HiroIronclad] Battle visual bridge initialized; native animator retained.");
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
        => ClassDB.Instantiate(nativeClass).AsGodotObject() as Resource
           ?? throw new InvalidOperationException("Native Spine class unavailable: " + nativeClass);

    internal static Resource LoadConvertedRuntime(string directory, string stem = "Hiro", string[]? requiredClips = null)
    {
        string atlasPath = Path.Combine(directory, stem + ".atlas").Replace('\\', '/');
        string skelPath = Path.Combine(directory, stem + ".skel").Replace('\\', '/');
        string jsonPath = Path.Combine(directory, stem + ".spine-json").Replace('\\', '/');
        string skeletonPath = File.Exists(skelPath) ? skelPath : jsonPath;
        if (!File.Exists(skeletonPath) || !File.Exists(atlasPath))
            throw new FileNotFoundException("Convert the 3.8.75 export to 4.2.43 and stage Hiro.skel (or Hiro.spine-json), Hiro.atlas and its PNG pages in runtime/.");
        var atlas = CreateNativeResource("SpineAtlasResource");
        if (atlas.Call("load_from_atlas_file", atlasPath).AsInt32() != (int)Error.Ok)
            throw new InvalidDataException("Cannot read Hiro.atlas.");
        var textures = atlas.Call("get_textures").AsGodotArray();
        if (textures.Count == 0 || textures.Any(value => value.AsGodotObject() is not Texture2D))
            throw new InvalidDataException("Atlas texture page loading failed.");
        var skeleton = CreateNativeResource("SpineSkeletonFileResource");
        if (skeleton.Call("load_from_file", skeletonPath).AsInt32() != (int)Error.Ok)
            throw new InvalidDataException("Spine rejected the skeleton file; do not rename a 3.8 file as 4.2.");
        var data = CreateNativeResource("SpineSkeletonDataResource");
        data.Call("set_atlas_res", atlas);
        data.Call("set_skeleton_file_res", skeleton);
        data.Call("set_default_mix", .05f);
        if (!data.Call("is_skeleton_data_loaded").AsBool())
            throw new InvalidDataException("Spine could not assemble skeleton and atlas.");
        if (data.Call("get_version").AsString() != "4.2.43")
            throw new InvalidDataException("This development build expects an actual 4.2.43 export.");
        foreach (string clip in requiredClips ?? RequiredClips)
            if (data.Call("find_animation", clip).AsGodotObject() == null)
                throw new InvalidDataException("Missing native animation: " + clip);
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
        PowerVisualSystem.CastGlint(sprite);
        return false;
    }
}
