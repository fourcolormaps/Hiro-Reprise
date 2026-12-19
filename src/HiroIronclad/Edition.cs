using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Runs;
using System.Security.Cryptography;
using System.Text;

namespace HiroIronclad;
internal sealed partial class PowerVisualSettings
{
    // Kept with the per-account presentation settings. Older files retain their saved style.
    public string CardArtStyle {get;set;}="Classic";
    public bool EnableLastFlower {get;set;}=true;
    public bool EnableRecall {get;set;}=true;
    public bool EnableBossEntrance {get;set;}=true;
    public bool EnableBossFinish {get;set;}=true;
    public bool EnableIdleGestures {get;set;}=true;
    public bool EnableWitchRegalia {get;set;}=true;
    public bool EnableRainEnding {get;set;}=true;
    public bool EnablePromiseEnding {get;set;}=true;
    public bool EnableJourney {get;set;}=true;
    public bool EnableCampGestures {get;set;}=true;
    public bool EnablePerfectVictory {get;set;}=true;
    public bool EnableDuoSelect {get;set;}=true;
    public bool EnableEnergyClock {get;set;}=true;
    public bool EnableSealButton {get;set;}=true;
    public bool EnableRoseRoute {get;set;}=true;
    public bool EnableCrystalHealth {get;set;}=true;
    public bool EnableRainMenu {get;set;}=true;
    public bool EnableWarriorRelics {get;set;}=true;
    public bool EnableScore {get;set;}=true;
    public int MusicVolume {get;set;}=68;
    public int EffectTier {get;set;}=2;
    public bool EnableScoreWitch {get;set;}=true;
    public bool EnableScoreBoss {get;set;}=true;
    internal void ValidateEdition(){
        if(CardArtStyle is not ("Classic" or "Simple" or "Vanilla")) CardArtStyle="Classic";
        PresentationVersion=Math.Max(PresentationVersion,2);
        EnableCardEffects=EnableAttackEffects||EnableSkillEffects||EnablePowerEffects;
        MusicVolume=Math.Clamp(MusicVolume,0,100);
        EffectTier=Math.Clamp(EffectTier,0,3);
        KeepSoloArt=KeepSoloArt?.Where(x=>!string.IsNullOrWhiteSpace(x)).Distinct(StringComparer.OrdinalIgnoreCase).ToArray()??[];
    }
}
internal static partial class Edition
{
    internal static PowerVisualSettings Opt=>Duet.Settings;
    internal static string DirectoryName="";
    internal static string Asset(string path)=>Path.Combine(DirectoryName,"runtime","reprise",path);
    // Reuse these two full-screen paintings across the title, selection and album.
    // HUD textures already have individual owners. Ending images aren't pinned.
    static readonly Dictionary<string,ImageTexture> sharedPaintings=new(2,StringComparer.Ordinal);
    internal static ImageTexture? Texture(string name) {
        if(sharedPaintings.TryGetValue(name,out var hit)&&GodotObject.IsInstanceValid(hit))return hit;
        var path=Asset(name+".png");
        if(!File.Exists(path))return null;
        using var pic=new Image();
        if(pic.Load(path)!=Error.Ok||pic.IsEmpty())return null;
        pic.GenerateMipmaps();
        var texture=ImageTexture.CreateFromImage(pic);
        if(name is "menu" or "salon")sharedPaintings[name]=texture;
        return texture;
    }
    // The ending remembers only the start time and a digest of this run's seed.
    // A separate tiny local marker keeps the promise across a restart. Never serialize
    // or alter run data and never generate RNG values in the game.
    internal static long StartTime;
    internal static bool Witness;
    private static string Journal(string seed) {
        string id=Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(StartTime+"|"+seed)))[..24];
        return "recall-"+id+".dat";
    }
    internal static void Remember(string seed) {
        Witness=true;
        if(StartTime<=0)return;
        Duet.Try("bookmark",()=>{
            var path=Journal(seed);
            if(!UserFiles.Store.Exists(path) && !UserFiles.Store.WriteText(path,"Reprise"))
                throw new IOException("Could not save story bookmark");
        });
    }
    internal static bool Returned(string seed,long epoch) =>
        (Witness&&(epoch==StartTime||epoch==0)) || (StartTime>0&&epoch==StartTime&&UserFiles.Store.Exists(Journal(seed)));
}
[HarmonyPatch(typeof(RunManager),"InitializeShared")]
internal static class RepriseRun{
    static void Postfix(long startTime){
        Edition.StartTime=startTime;Edition.Witness=false;
    }
}
