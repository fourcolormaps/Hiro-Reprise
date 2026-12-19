using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Screens.Shops;
using MegaCrit.Sts2.Core.Entities.RestSite;
using MegaCrit.Sts2.Core.Models.Characters;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Models.Acts;

namespace HiroIronclad;

internal static partial class Duet
{
    const string StageName="HiroPair";
    private static Node2D? Stage(Node2D actor)=>actor.GetNodeOrNull<Node2D>(StageName);
    internal static int Chapter(IRunState state)=>state.CurrentActIndex>0?Math.Clamp(state.CurrentActIndex+1,1,3)
        : state.Act switch { Glory=>3,Hive=>2,_=>1 };
    static string lastCamp="";
    internal static string DealCamp(){
        var deck=new[]{"tea","petal","doze"}.Where(x=>x!=lastCamp).ToArray();
        return lastCamp=deck[StageRandom.Next(deck.Length)];
    }
    internal static void StagePair(Node2D actor,bool rest,float target=612,int chapter=1)
    {
        if(!Settings.EnableEmaScenes||Partner==null||Script==null||Stage(actor)!=null)return;
        var hiro=actor.GetNodeOrNull<Node2D>("SpineSprite");
        if(hiro==null||!hiro.HasMeta("hiro_social_skin"))return;
        // The guest stays inside a plain Node2D. Ironclad's own direct Spine child
        // and the merchant's child index are the only ones the room controls.
        bool quietCamp=rest&&!Settings.EnableAmbientEffects;
        var layer=quietCamp?new Node2D{Name=StageName}:NewLayer(StageName);
        if(layer==null)return;
        var initial=hiro.Transform;
        var initialMode=hiro.ProcessMode;
        var initialVisible=hiro.Visible;
        Node2D? shadows=null;
        var original=actor.GetNodeOrNull<Sprite2D>("HiroRestSeat");
        var initialSeat=original?.Position??Vector2.Zero;
        try{
            var ratio=rest?Math.Abs(actor.GlobalScale.X):1f;
            if(ratio<=.05f)ratio=.38f;
            layer.Scale=new Vector2(1/ratio,1/ratio);
            actor.AddChild(layer);
            bool pair=rest&&chapter==3;
            bool nearer=rest&&chapter==2;
            var moment=rest&&Settings.EnableCampGestures?DealCamp():pair?"doze":"";
            var pos=rest?new Vector2(pair?66:nearer?target-78:target,300*ratio):new Vector2(hiro.HasMeta("hiro_merchant")?152:102,4);
            string clip=!rest?"offer_loop":pair?"sit_"+moment+"_loop":moment==""?"tea_loop":"camp_"+moment+"_loop";
            var ema=Companion(layer,clip,rest?.207f:.276f,rest&&!pair,pos);
            if(rest){
                hiro.Scale=Vector2.One*.55f;
                if(nearer){
                    hiro.Position+=Vector2.Right*78/ratio;
                    if(original!=null)original.Position+=Vector2.Right*78/ratio;
                }
                if(pair){
                    hiro.Visible=false;
                    hiro.ProcessMode=Node.ProcessModeEnum.Disabled;
                    if(original!=null)original.Position+=Vector2.Right*19/ratio;
                }
                if(SocialVisualAssets.SeatTexture is { } seat){
                    var mirror=new Sprite2D{Name="SecondSeat",Texture=seat,
                        Position=pos+new Vector2(pair?53:31,-120*ratio),Scale=new Vector2(-.55f*ratio,.55f*ratio)};
                    layer.AddChild(mirror);
                    layer.MoveChild(mirror,0);
                }
            }else{
                hiro.Position=new Vector2(hiro.HasMeta("hiro_merchant")?-161:-99,0);
            }
            // Synchronize only the visual loop. No use of the game's random stream.
            var state=new MegaSprite(hiro).GetAnimationState();
            if(rest&&!pair&&moment!=""){
                var area=chapter==2?"hive":"overgrowth";
                state.SetAnimation(area+"_"+moment+"_loop");
            }
            using(var track=state.GetCurrent(0))track?.SetTrackTime(0);
            if(!quietCamp){
                layer.Set("shop_decoration",Settings.EnableAmbientEffects);
                layer.Set("extra_sparks",Settings.EnableFlashes);
                layer.Call("stage_pair",hiro,ema,rest);
                if(rest)layer.Call("story",chapter,moment,Settings.EffectTier);
            }
            shadows=NewLayer("HiroFloor");
            if(shadows!=null){
                shadows.Scale=layer.Scale;
                actor.AddChild(shadows);actor.MoveChild(shadows,rest?0:hiro.GetIndex());
                shadows.Call("ground",hiro,ema,rest);
                // The merchant controller uses child 0 for its player animation.
                // Keep that index intact even when shadows move behind the sprites.
                if(!rest){actor.MoveChild(hiro,0);shadows.ShowBehindParent=true;}
            }
            GD.Print("[Duet] Joined "+(rest?"campfire":"shop")+" at "+pos+" / "+ratio+"  "+chapter+" "+clip);
        }catch{
            hiro.Transform=initial;
            hiro.Visible=initialVisible;
            hiro.ProcessMode=initialMode;
            shadows?.QueueFree();
            if(original!=null)original.Position=initialSeat;
            layer.QueueFree();
            throw;
        }
    }
    internal static void Shop(NMerchantRoom room)
    {
        if(room.PlayerVisuals.Count==1)StagePair(room.PlayerVisuals[0],false);
        foreach(var actor in room.PlayerVisuals){
            if(Stage(actor)!=null)continue;
            var hero=actor.GetNodeOrNull<Node2D>("SpineSprite");
            if(hero?.HasMeta("hiro_merchant")!=true)continue;
            var state=new MegaSprite(hero).GetAnimationState();
            state.SetAnimation("window_loop");
        }
    }
    internal static void Camp(NRestSiteRoom room)
    {
        if(room.characterAnims.Count!=1)return;
        var actor=room.characterAnims[0];
        if(actor.Player.Character is not Ironclad || actor.Player.RunState.Players.Count!=1)return;
        var other=room.GetNodeOrNull<Control>("BgContainer/Character_2");
        var distance=other==null?613:other.GlobalPosition.X-actor.GlobalPosition.X;
        int chapter=Settings.EnableJourney?Chapter(actor.Player.RunState):1;
        StagePair(actor,true,distance is >470 and <770 ? distance : 613,chapter);
    }
    internal static void LeaveShop(NMerchantInventory inv)
    {
        if(NMerchantRoom.Instance?.PlayerVisuals.FirstOrDefault() is not {} actor||Stage(actor) is not {} cast)return;
        // The inventory's floating thank-you is randomly placed, and persists
        // during the fade to the room. Keep the bubble over the counter.
        if(inv.GetNodeOrNull<NMerchantDialogue>("%Dialogue") is {} text){
            var x=text.Position.X;
            if(x<1110f)
                text.CreateTween().TweenProperty(text,"position:x",1240f,.36)
                    .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
        }
        if(inv.HasMeta("hiro_gift")){
            inv.RemoveMeta("hiro_gift");
            cast.Call("moment","gift");
        }
    }
    internal static void Rested(NRestSiteRoom room,RestSiteOption option)
    {
        if(room.characterAnims.Count==1){
            var rest=option is HealRestSiteOption;
            if(Stage(room.characterAnims[0]) is {} display&&display.HasMethod("moment"))
                display.Call("moment",rest?"rest":"smith");
        }
    }
}

[HarmonyPatch(typeof(NMerchantRoom),"AfterRoomIsLoaded")]
internal static class MerchantMeet
{
    static void Postfix(NMerchantRoom __instance)=>Duet.Try("shop",()=>Duet.Shop(__instance));
}

[HarmonyPatch(typeof(NRestSiteRoom),nameof(NRestSiteRoom._Ready))]
internal static class FiresideMeet
{
    static void Postfix(NRestSiteRoom __instance)=>Duet.Try("campfire",()=>Duet.Camp(__instance));
}
[HarmonyPatch(typeof(NMerchantInventory),"OnPurchaseCompleted")]
internal static class FlowerGift
{
    static void Postfix(NMerchantInventory __instance){
        if(Duet.Settings.EnableEmaScenes&&NMerchantRoom.Instance?.PlayerVisuals.FirstOrDefault()?.HasNode("HiroPair")==true)
            __instance.SetMeta("hiro_gift",true);
    }
}
[HarmonyPatch(typeof(NMerchantInventory),nameof(NMerchantInventory.Close))]
internal static class LeaveMerchant
{
    static void Postfix(NMerchantInventory __instance)=>Duet.Try("gift",()=>Duet.LeaveShop(__instance));
}
[HarmonyPatch(typeof(NRestSiteRoom),nameof(NRestSiteRoom.AfterSelectingOption))]
internal static class CampfireChoice
{
    static void Postfix(NRestSiteRoom __instance,RestSiteOption option)=>Duet.Try("rest",()=>Duet.Rested(__instance,option));
}
