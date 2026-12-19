using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Nodes.RestSite;
using MegaCrit.Sts2.Core.Nodes.Screens.Shops;

namespace HiroIronclad;

internal static class SocialVisualAssets
{
    private static Resource? _fireside;
    private static string _runtime="";
    private static bool _attempted;
    internal static Resource? Market {get;private set;}
    internal static Resource? Data
    {
        get{
            if(!_attempted){
                _attempted=true;
                try{
                    _fireside=ModEntry.LoadConvertedRuntime(Path.Combine(_runtime,"social"),"HiroSocial",
                        ["overgrowth_loop","hive_loop","glory_loop","relaxed_loop","_tracks/light_off","_tracks/light_on"]);
                }catch(Exception ex){GD.PushWarning("[HiroIronclad] Camp and fallback look unavailable. "+ex.Message);}
            }
            return _fireside;
        }
    }
    internal static bool CanShare(string runtime)
    {
        try{
            foreach(var (file,digest) in ShopSeal.Mapping){
                using var input=File.OpenRead(Path.Combine(runtime,file));
                if(Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(input))!=digest)throw new InvalidDataException(file);
            }
            return true;
        }catch(Exception ex){GD.PushWarning("[HiroIronclad] Merchant add-on unavailable, using previous shop pose. "+ex.Message);return false;}
    }
    internal static void TryLoadMarket(string runtime,Resource atlas)
    {
        try{
            Market=ModEntry.LoadBoundSkeleton(Path.Combine(runtime,"Market.skel").Replace('\\','/'),atlas,
                ["relaxed_loop","window_loop","_tracks/light_off","_tracks/light_on"]);
        }catch(Exception ex){GD.PushWarning("[HiroIronclad] Merchant animation unavailable. "+ex.Message);}
    }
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
    internal static void Initialize(string runtime,bool shared)
    {
        _runtime=runtime;
        if(!shared)Market=null;
        if(Market!=null)GD.Print("[HiroIronclad] Merchant 03B ready, shared battle atlas.");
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
        if (sprite?.GetClass() != "SpineSprite" || sprite.HasMeta("hiro_social_skin")) return false;
        var shop=!rest&&Market!=null;
        var chosen=shop?Market:Data;
        if(chosen==null || (rest&&SeatTexture==null))return false;
        sprite.Set("skeleton_data_res",chosen);
        if(shop){
            sprite.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
            sprite.SetMeta("hiro_merchant",true);
        }
        // Rest-site origin is the seat centre, while the new rig origin is the floor.
        // Shop origin is already the floor; the requested shop direction is right.
        sprite.Position = rest ? new Vector2(30, 300) : Vector2.Zero;
        sprite.Scale = rest ? new Vector2(.50f, .50f) : Vector2.One*(shop?.374f:.49f);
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
