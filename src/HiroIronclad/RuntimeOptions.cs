using Godot;
namespace HiroIronclad;

// This runs only after a verified local save. The normal cast path never
// polls a file, walks the tree or rebuilds a sprite.
internal static partial class Edition
{
    internal static void ApplyPreferences(PowerVisualSettings previous)
    {
        var s=Opt;
        Duet.Try("retire old effects",SignatureEffects.Resync);
        Duet.Try("effect preferences",()=>SignatureEffects.Init(previous));
        FirstCast.Prepare(s);
        Duet.Try("companion preferences",Duet.SyncArt);
        Duet.Try("HUD preferences",()=>Retheme(previous));
        if(s.CardArtStyle!=previous.CardArtStyle||s.EnableEmaCardArt!=previous.EnableEmaCardArt||
            !s.KeepSoloArt.SequenceEqual(previous.KeepSoloArt))
            Duet.Try("card settings",Duet.SendCardSettings);
        foreach(var pair in PowerVisualSystem.Creatures)
            Duet.Try("actor preferences",()=>pair.Value.RefreshPreferences(previous));
        if(s.EnableScore!=previous.EnableScore||s.MusicVolume!=previous.MusicVolume||
            s.EnableScoreBoss!=previous.EnableScoreBoss||s.EnableScoreWitch!=previous.EnableScoreWitch)
            Duet.Try("music preferences",RefreshScore);
        if(TitleRoot?.TryGetTarget(out var title)==true&&GodotObject.IsInstanceValid(title)&&title.IsInsideTree())
            Duet.Try("theme",()=>Wallpaper(title));
        TrimBook();
    }
    internal static void TrimBook()
    {
        if(!Opt.EnableRainMenu&&sharedPaintings.Remove("menu",out var menu))menu.Dispose();
        if(!Opt.EnableDuoSelect&&sharedPaintings.Remove("salon",out var salon))salon.Dispose();
        if(!Opt.EnableScore&&!InAlbum)ReleaseSongs();
        if(!Opt.EnableEnergyClock){dial?.Dispose();dial=null;}
        if(!Opt.EnableCrystalHealth){shield?.Dispose();shield=null;}
        if(!Opt.EnableSealButton&&!Opt.EnableRoseRoute){seal?.Dispose();seal=null;}
    }
}

internal sealed partial class PowerVisualContext
{
    internal void RefreshPreferences(PowerVisualSettings before)
    {
        if(_disposed||!_subscribed||!Alive()||!Sprite.IsInsideTree())return;
        if(before.EnablePowerResponses!=Plan.EnablePowerResponses||before.PowerLight!=Plan.PowerLight){
            ClearPowerEvents();
            if(PowerMoves.Respond)foreach(var p in _creature.Powers)Listen(p);
        }
        if(!Plan.AttackLight)ClosePyre();
        if(!Plan.AnyCut){_nextPanel=0;_panelAfter.Clear();_panel=null;}
        if(!Plan.EnableAmbientEffects)SetAura("power_clear");
        if(!Plan.EnableFlashes&&before.EnableFlashes)_state.SetAnimation("power_clear",false,2);
        if(!Plan.EnableIdleGestures)StopGestures();
        else if(!before.EnableIdleGestures)Rest(9f);
        foreach(string key in _overlays.Keys.ToArray()){
            if(!Plan.AllowsMoment(key)){HideMoment(key);continue;}
            var fx=_overlays[key];
            if(!Showable(fx)){_overlays.Remove(key);continue;}
            fx.Set("extra_sparks",Plan.EnableFlashes);
            fx.Call("intensity",Plan.EffectTier);
        }
        _level=Plan.Level(_strength);
        // Do not force a form, reset a combo, interrupt an attack, or simulate a gameplay event.
        if(!_transforming&&!(_demon&&CrownQueued&&!_stopped))ApplyAppearance();
        else Wardrobe();
    }
}

internal static partial class Duet
{
    private static bool NeedsCanvas {
        get {
            var s=Settings;
            return s.EnableEmaScenes||s.EnablePrologue||s.EnableCurtainCall||s.EnableLastFlower||
                s.EnableRecall||s.EnableHealingBloom||s.EnableGuardAndHurt&&s.EnableImpactAccents||
                s.EnableAmbientEffects||s.Wards||s.EnableEmaEffects&&s.PowerLight||s.AttackLight||
                s.EnableEnergyClock||s.EnableSealButton||s.EnableRoseRoute||s.EnableCrystalHealth;
        }
    }
    internal static void EnsureCanvas(){
        if(Script!=null)return;
        Script=SignatureEffects.LoadScript("Together");
        SignatureEffects.Warm(Script);
    }
    private static readonly string[] OtherRelics=["Brimstone","CharonsAshes","DemonTongue","PaperPhrog","RedSkull","RuinedHelmet","SelfFormingClay","BlackBlood"];
    private static void DropBrooch(string key){
        if(collection.Remove(key,out var icons))foreach(var icon in icons)icon.Dispose();
    }
    internal static void Brooches(bool preview=false){
        if(preview||Settings.EnableBloomRelic){
            if(Icon==null)Try("relic",InitRelic);
        }else{
            Icon=Large=Outline=null;DropBrooch("BurningBlood");
        }
        foreach(string name in OtherRelics){
            if(!preview&&!Settings.EnableWarriorRelics){DropBrooch(name);continue;}
            if(!collection.ContainsKey(name))Try("brooch "+name,()=>LoadBrooch(name,Edition.Asset("relics/"+name+".png")));
        }
    }
    internal static void SyncArt(){
        if(NeedsCanvas)Try("canvas",EnsureCanvas);
        else Script=null;
        if(Settings.PartnerArt)Try("partner",EnsureCompanion);
        else {Partner?.Dispose();Partner=null;}
        Brooches();
    }
}
