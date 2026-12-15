using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.RestSite;
using MegaCrit.Sts2.Core.Nodes.Screens.Shops;

namespace HiroIronclad;

internal static class SocialVisualAssets
{
    internal static Resource? Data;
    internal const string SeatTexturePath = "res://images/rooms/rest_sites/overgrowth/overgrowth_rest_site_l_log.png";
    private static Texture2D? _seatTexture;
    internal static Texture2D? SeatTexture
    {
        get
        {
            if(!GodotObject.IsInstanceValid(_seatTexture))
                _seatTexture=ResourceLoader.Load<Texture2D>(SeatTexturePath,null,ResourceLoader.CacheMode.Ignore);
            return _seatTexture;
        }
    }
    internal static void Initialize(string modDirectory)
    {
        // A missing optional scene asset must not disable the accepted battle rig.
        try
        {
            Data = ModEntry.LoadConvertedRuntime(Path.Combine(modDirectory, "runtime", "social"), "HiroSocial",
                ["overgrowth_loop", "hive_loop", "glory_loop", "relaxed_loop", "_tracks/light_off", "_tracks/light_on"]);
            _ = SeatTexture ?? throw new FileNotFoundException("Missing native campfire log texture.");
            GD.Print("[HiroIronclad] Campfire and shop scene resources loaded (Spine 4.2.43).");
        }
        catch (Exception error)
        {
            Data = null;
            GD.PushWarning("[HiroIronclad] Social scenes retained original appearance: " + error.Message);
        }
    }

    internal static void AddRestSeat(NRestSiteCharacter character)
    {
        var texture=SeatTexture;
        if (texture == null || character.HasNode("HiroRestSeat")) return;
        // Read the game's native log at runtime; do not redistribute original art.
        var seat = new Sprite2D { Name = "HiroRestSeat", Texture = texture,
            Position = new Vector2(-50,180), Scale = new Vector2(.55f,.55f) };
        character.AddChild(seat);
        character.MoveChild(seat, 0);
        // Native FlipX also handles direct Sprite2D children, including this seat.
    }

    internal static bool Replace(Node2D? sprite, bool rest)
    {
        if (Data == null || sprite?.GetClass() != "SpineSprite" || sprite.HasMeta("hiro_social_skin")) return false;
        sprite.Set("skeleton_data_res", Data);
        // Rest-site origin is the seat centre, while the new rig origin is the floor.
        // Shop origin is already the floor; the requested shop direction is right.
        sprite.Position = rest ? new Vector2(30, 300) : Vector2.Zero;
        sprite.Scale = rest ? new Vector2(.50f, .50f) : new Vector2(.49f, .49f);
        sprite.SetMeta("hiro_social_skin", true);
        GD.Print("[HiroIronclad] " + (rest ? "Campfire" : "Shop") + " Ironclad replaced by Hiro; native scene controller retained.");
        return true;
    }
}

[HarmonyPatch(typeof(NRestSiteCharacter), nameof(NRestSiteCharacter.Create))]
[HarmonyPriority(Priority.Last)]
internal static class RestSiteVisualPatch
{
    private static void Postfix(Player player, NRestSiteCharacter __result)
    {
        if (player.Character is not Ironclad || __result == null || __result.IsInsideTree()) return;
        try
        {
            if (SocialVisualAssets.Replace(__result.GetNodeOrNull<Node2D>("SpineSprite"), true))
                SocialVisualAssets.AddRestSeat(__result);
        }
        catch (Exception error) { GD.PushWarning("[HiroIronclad] Campfire replacement failed: " + error.Message); }
    }
}

[HarmonyPatch(typeof(NMerchantCharacter), nameof(NMerchantCharacter._Ready))]
internal static class MerchantPlayerVisualPatch
{
    private static void Prefix(NMerchantCharacter __instance)
    {
        // This is the player in the shop, not the shopkeeper. Other characters stay intact.
        if (__instance.SceneFilePath != "res://scenes/merchant/characters/ironclad_merchant.tscn") return;
        try { SocialVisualAssets.Replace(__instance.GetChildOrNull<Node2D>(0), false); }
        catch (Exception error) { GD.PushWarning("[HiroIronclad] Shop replacement failed: " + error.Message); }
    }
}
