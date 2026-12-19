using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes.Audio;
using MegaCrit.Sts2.Core.Saves;
namespace HiroIronclad;
internal static partial class Edition
{
    private static readonly Dictionary<string,AudioStreamOggVorbis> arrangements=[];
    private static AudioStreamPlayer? deck;
    private static AudioStreamPlayer? release;
    private static Node2D? listener;
    private static string variation="";
    private static bool playingBoss,playingWitch;
    private static float background=.5f,fade=1;
    // Godot applies the squared master fader on its Master bus already,
    // including the game's own fade to silence in the background.
    private static bool virtualFader;
    internal static bool Scoring=>deck!=null&&GodotObject.IsInstanceValid(deck)&&!deck.IsQueuedForDeletion()&&deck.IsInsideTree()&&deck.Playing;
    private static AudioStreamPlayer? preview;
    private static bool InAlbum=>preview!=null&&GodotObject.IsInstanceValid(preview)&&preview.IsInsideTree()&&!preview.IsQueuedForDeletion();
    private static float ScoreGain=>InAlbum?0:Gain;
    private static float Gain=>Math.Clamp(background*background*Opt.MusicVolume*.0145f,0,1.4f);
    internal static void VolumeChanged(float amount){
        background=amount;
        if(Scoring&&deck!=null)deck.VolumeLinear=ScoreGain*fade;
        if(InAlbum)preview!.VolumeLinear=Gain;
        if(release!=null&&GodotObject.IsInstanceValid(release))release.VolumeLinear=Math.Min(Gain,release.VolumeLinear);
    }
    internal static void SetBgm(ref float volume){
        if(!virtualFader)VolumeChanged(volume);
        if(Scoring||InAlbum)volume=0;
    }
    private static void RestoreBus(){
        if(NAudioManager.Instance is not {} driver)return;
        virtualFader=true;
        try{driver.SetBgmVol(Scoring||InAlbum?0:background);}finally{virtualFader=false;}
    }
    private static AudioStreamOggVorbis? Song(string title){
        if(arrangements.TryGetValue(title,out var song))return song;
        string file=Asset("music/"+title+".ogg");
        if(!File.Exists(file))return null;
        song=AudioStreamOggVorbis.LoadFromFile(file);
        if(song==null)return null;
        if(song.GetLength()<10){song.Dispose();return null;}
        song.Loop=true;
        arrangements.Add(title,song);
        return song;
    }
    private static void StopListening(Control page){
        if(preview==null||!GodotObject.IsInstanceValid(preview)||preview.GetParent()!=page)return;
        preview.Stop();
        preview.QueueFree();
        preview=null;
        if(Scoring)deck!.VolumeLinear=Gain*fade;
        RestoreBus();
    }
    private static AudioStreamPlayer Listen(Control page,string title){
        var song=Song(title)??throw new InvalidDataException(title);
        float t=InAlbum?preview!.GetPlaybackPosition():0;
        var old=InAlbum?preview:null;
        if(!Scoring&&old==null)background=SaveManager.Instance.SettingsSave.VolumeBgm;
        var next=new AudioStreamPlayer{Name="Listen_"+title,Stream=song,VolumeLinear=0,Bus="Master",ProcessMode=Node.ProcessModeEnum.Always};
        page.AddChild(next);
        next.Play(t%(float)song.GetLength());
        if(!next.Playing){next.QueueFree();throw new InvalidDataException(title);}
        preview=next;
        if(Scoring)deck!.VolumeLinear=0;
        if(release!=null&&GodotObject.IsInstanceValid(release))release.VolumeLinear=0;
        RestoreBus();
        if(old!=null){
            float v=old.VolumeLinear;
            var down=old.CreateTween();
            down.TweenMethod(Callable.From<float>(a=>{
                if(GodotObject.IsInstanceValid(old))old.VolumeLinear=InAlbum?Math.Min(Gain,v)*a:0;
            }),1f,0f,.32);
            down.TweenCallback(Callable.From(old.QueueFree));
        }
        next.CreateTween().TweenMethod(Callable.From<float>(a=>{
            if(preview==next&&GodotObject.IsInstanceValid(next))next.VolumeLinear=Gain*a;
        }),0f,1f,.34);
        return next;
    }
    private static void ReleaseSongs(){
        foreach(var audio in arrangements.Values)audio.Dispose();
        arrangements.Clear();
    }
    internal static void RefreshScore(){
        if(listener!=null&&GodotObject.IsInstanceValid(listener)&&listener.IsInsideTree())Music(listener,playingBoss,playingWitch);
        if(!Opt.EnableScore||Opt.MusicVolume==0){
            if(release!=null&&GodotObject.IsInstanceValid(release)&&!release.IsQueuedForDeletion()){
                release.Stop();release.QueueFree();
            }
            release=null;ReleaseSongs();
        }
    }
    private static void FadeOut(AudioStreamPlayer current,double duration){
        if(!GodotObject.IsInstanceValid(current)||current.IsQueuedForDeletion())return;
        if(release!=null&&GodotObject.IsInstanceValid(release)&&!release.IsQueuedForDeletion())release.QueueFree();
        release=current;
        if(!current.IsInsideTree()||!current.Playing){current.QueueFree();return;}
        var transition=current.CreateTween();
        float initial=current.VolumeLinear;
        transition.TweenMethod(Callable.From<float>(x=>{
            if(GodotObject.IsInstanceValid(current))current.VolumeLinear=Math.Min(ScoreGain,initial)*x;
        }),1f,0f,duration).SetTrans(Tween.TransitionType.Sine);
        transition.TweenCallback(Callable.From(current.QueueFree));
    }
    internal static void EndMusic(Node2D source,bool detach=true){
        if(source!=listener)return;
        if(detach)listener=null;
        var old=deck;
        deck=null;variation="";
        if(old==null)return;
        RestoreBus();
        FadeOut(old,.36);
    }
    internal static void Music(Node2D source,bool boss,bool witch)
    {
        if(!source.IsInsideTree()||source.IsQueuedForDeletion())return;
        if(listener!=null&&listener!=source)EndMusic(listener);
        listener=source;playingBoss=boss;playingWitch=witch;
        if(!Opt.EnableScore||Opt.MusicVolume==0){EndMusic(source,false);return;}
        string title=witch&&Opt.EnableScoreWitch?"witch":boss&&Opt.EnableScoreBoss?"boss":"walk";
        if(variation==title&&Scoring){deck!.VolumeLinear=ScoreGain*fade;return;}
        AudioStreamOggVorbis? song;
        try{song=Song(title);}
        catch{EndMusic(source,false);throw;}
        // A disabled variation must not keep playing when the requested
        // replacement is missing. Give the native bus its previous volume.
        if(song==null){EndMusic(source,false);return;}
        var old=Scoring?deck:null;
        if(old==null){
            var save=SaveManager.Instance.SettingsSave;
            background=save.VolumeBgm;
        }
        float pos=(old?.GetPlaybackPosition()??0f)%Math.Max(.1f,(float)song.GetLength());
        var next=new AudioStreamPlayer{Name="HiroScore_"+title,Stream=song,VolumeLinear=0f,Bus="Master",ProcessMode=Node.ProcessModeEnum.Always};
        try{
            source.AddChild(next);
            next.Play(pos);
            if(!next.Playing){next.QueueFree();EndMusic(source,false);return;}
            deck=next;variation=title;fade=0;
            RestoreBus();
            if(old!=null)FadeOut(old,.87);
            var up=next.CreateTween();
            up.TweenMethod(Callable.From<float>(x=>{
                if(deck!=next||!GodotObject.IsInstanceValid(next))return;
                fade=x;
                next.VolumeLinear=ScoreGain*x;
            }),0f,1f,old==null?.42:.84).SetTrans(Tween.TransitionType.Sine);
            GD.Print($"[Reprise] Score {title} at {pos:F2}s.");
        }catch{
            next.QueueFree();
            deck=old;variation="";
            RestoreBus();
            throw;
        }
    }
}
[HarmonyPatch(typeof(NAudioManager),nameof(NAudioManager.SetBgmVol))]
internal static class PlayerBus {
    static void Prefix(ref float volume){try{Edition.SetBgm(ref volume);}catch(Exception e){GD.PushWarning("[Reprise] music bus "+e.Message);}}
}
