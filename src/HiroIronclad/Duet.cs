using System.Reflection;
using System.IO.Compression;
using System.Security.Cryptography;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Relics;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;

namespace HiroIronclad;

internal static partial class Duet
{
    internal static PowerVisualSettings Settings=>PowerVisualSystem.Settings;
    // Keep private idle choices independent of the game's run RNG, mod RNGs
    // and System.Random.Shared. These calls run on the Godot main thread.
    internal static readonly System.Random StageRandom = new();
    static string root="";
    internal static GDScript? Script;
    internal static Resource? Partner;
    static readonly Dictionary<string,string> art=new(StringComparer.OrdinalIgnoreCase);
    internal static ImageTexture? Icon,Large,Outline;
    static bool hooked;
    private static readonly HashSet<string> MissingArt=new(StringComparer.Ordinal);
    internal static void Try(string section,Action fn)
    {
        try{fn();}
        catch(FileNotFoundException e) when(section=="partner"||section=="relic"||section.StartsWith("brooch ",StringComparison.Ordinal)){
            // Re-entering preferences may retry missing optional art. Report
            // each missing asset once, and leave all other failures visible.
            if(MissingArt.Add(section))GD.PushWarning("[Duet] Optional "+section+" unavailable. "+e.Message);
        }
        catch(Exception e){GD.PushWarning("[Duet] "+section+": "+e.Message);}
    }
    internal static void Initialize(string folder)
    {
        root=Path.Combine(folder,"runtime","duet");
        Edition.DirectoryName=folder;
        SyncArt();
        CollectAlternates();
        GD.Print($"[Duet] 2.0.0 • Ema={Partner!=null}, VFX={Script!=null}, brooch={Icon!=null}, alternates={art.Count}");
    }
    static void CollectAlternates()
    {
        art.Clear();
        if(Settings.EnableEmaCardArt)Try("art",()=>{
            var kept=new HashSet<string>(Settings.KeepSoloArt??[],StringComparer.OrdinalIgnoreCase);
            foreach(var id in new[]{"TANK","TWIN_STRIKE","NOT_YET","DARK_EMBRACE"}){
                var path=Path.Combine(root,"cards",id.ToLowerInvariant()+".png");
                if(!kept.Contains(id)&&HasPngEnds(path))art[id]=path;
            }
        });
    }
    internal static void EnsureCompanion(){
        Partner??=ModEntry.LoadConvertedRuntime(root,"Ema",["offer_loop","tea_loop","together_loop","sit_petal_loop","sit_tea_loop","sit_doze_loop","rush","catch"]);
    }
    private static bool HasPngEnds(string path)
    {
        // Ignore a missing or truncated optional painting, preserving HiroCards' original.
        if(!File.Exists(path))return false;
        try{
            using var stream=File.OpenRead(path);
            if(stream.Length<57)return false;
            Span<byte> chunk=stackalloc byte[8];
            stream.ReadExactly(chunk);
            if(!chunk.SequenceEqual(new byte[]{137,80,78,71,13,10,26,10}))return false;
            stream.Seek(-8,SeekOrigin.End);
            stream.ReadExactly(chunk);
            return chunk.SequenceEqual(new byte[]{73,69,78,68,174,66,96,130});
        }catch(IOException){return false;}catch(UnauthorizedAccessException){return false;}
    }
    private static readonly Dictionary<string, ImageTexture[]> collection=new(StringComparer.Ordinal);
    internal static Texture2D? Relic(RelicModel model,int kind){
        string key=model.GetType().Name;
        if(model is BurningBlood?!Settings.EnableBloomRelic:!Settings.EnableWarriorRelics)return null;
        return collection.TryGetValue(key,out var brooch)?brooch[kind]:null;
    }
    private static void InitRelic()
    {
        LoadBrooch("BurningBlood",Path.Combine(root,"relic.png"));
        var first=collection["BurningBlood"];
        Icon=first[0];Large=first[1];Outline=first[2];
    }
    // The original icon stays authoritative. A generated buffer is used only
    // for its exact source and only after checking its size and both digests.
    private static Image? Precomputed(string key,string file)
    {
        try{
            using var data=typeof(Duet).Assembly.GetManifestResourceStream("HiroIronclad.Brooch."+key+".hic");
            if(data==null)return null;
            Span<byte> digests=stackalloc byte[64];
            data.ReadExactly(digests);
            using var source=File.OpenRead(file);
            if(!SHA256.HashData(source).AsSpan().SequenceEqual(digests[..32]))return null;
            using var packed=new DeflateStream(data,CompressionMode.Decompress);
            byte[] pixels=GC.AllocateUninitializedArray<byte>(384*384*4);
            packed.ReadExactly(pixels);
            if(packed.ReadByte()!=-1||!SHA256.HashData(pixels).AsSpan().SequenceEqual(digests[32..]))return null;
            return Image.CreateFromData(384,384,false,Image.Format.Rgba8,pixels);
        }
        catch(Exception ex) when(ex is IOException or InvalidDataException or UnauthorizedAccessException){
            return null;
        }
    }
    private static void LoadBrooch(string key,string file)
    {
        if(!File.Exists(file))throw new FileNotFoundException($"Missing {Path.GetFileName(file)} for {key}.");
        var imported=Precomputed(key,file);
        using var full=imported??new Image();
        if(imported==null){
            if(full.Load(file)!=Error.Ok || full.IsEmpty())throw new InvalidDataException(key);
            if(full.GetFormat()!=Image.Format.Rgba8)full.Convert(Image.Format.Rgba8);
            full.FixAlphaEdges();
            full.Resize(384,384,Image.Interpolation.Lanczos);
        }
        using var small=Image.CreateFromData(384,384,false,Image.Format.Rgba8,full.GetData());
        small.Resize(96,96,Image.Interpolation.Lanczos);
        // Generate a silhouette for the game's own hover, flash and inventory shader.
        var src=small.GetData();
        byte[] border=new byte[src.Length];
        for(int y=0;y<96;y++)for(int x=0;x<96;x++){
            int index=(y*96+x)*4;byte a=0;
            for(int dy=-3;dy<=3;dy++)for(int dx=-3;dx<=3;dx++){
                if(dx*dx+dy*dy>9||(uint)(x+dx)>=96||(uint)(y+dy)>=96)continue;
                a=Math.Max(a,src[((y+dy)*96+x+dx)*4+3]);
            }
            border[index]=border[index+1]=border[index+2]=255;border[index+3]=a;
        }
        using var mask=Image.CreateFromData(96,96,false,Image.Format.Rgba8,border);
        mask.GenerateMipmaps();full.GenerateMipmaps();small.GenerateMipmaps();
        collection[key]=[ImageTexture.CreateFromImage(small),ImageTexture.CreateFromImage(full),ImageTexture.CreateFromImage(mask)];
    }
    static Action<string,Dictionary<string,string>>? configureCards;
    internal static Action<Control,string>? PreviewCard {get;private set;}
    internal static bool CardControlsAvailable => configureCards!=null;
    internal static void SendCardSettings()
    {
        CollectAlternates();
        if(configureCards==null)HookCards();
        else configureCards(Settings.CardArtStyle,art);
    }
    internal static void HookCards()
    {
        if(hooked)return;
        Try("HiroCards",()=>{
            var type=AppDomain.CurrentDomain.GetAssemblies().FirstOrDefault(a=>a.GetName().Name=="HiroCards")?.GetType("HiroCards.Catalog");
            if(type==null)return;
            const BindingFlags flags=BindingFlags.Static|BindingFlags.Public|BindingFlags.NonPublic;
            var configure=type.GetMethod("ConfigureStyles",flags,null,[typeof(string),typeof(Dictionary<string,string>)],null);
            if(configure!=null){
                configureCards=configure.CreateDelegate<Action<string,Dictionary<string,string>>>();
                PreviewCard=type.GetMethod("ShowStyleSample",flags,null,[typeof(Control),typeof(string)],null)
                    ?.CreateDelegate<Action<Control,string>>();
                configureCards(Settings.CardArtStyle,art);
                hooked=true;
                GD.Print("[Duet] Card styles linked.");
                return;
            }
            // Keep the paired images working when only the role component was upgraded.
            if(art.Count==0)return;
            var method=type?.GetMethod("ArtPath",BindingFlags.Static|BindingFlags.NonPublic|BindingFlags.Public,null,[typeof(string)],null);
            if(method?.ReturnType!=typeof(string))return;
            new Harmony("local.hiro.ironclad.paired_art").Patch(method,postfix:new HarmonyMethod(typeof(Duet),nameof(RedirectArt)));
            hooked=true;GD.Print("[Duet] Paired art linked, original files preserved.");
        });
    }
    private static void RedirectArt(string __0,ref string __result)
    {
        if(__0!=null&&art.TryGetValue(__0,out var path)&&File.Exists(path))__result=path;
    }
    internal static Node2D? NewLayer(string name)
    {
        if(Script?.New().AsGodotObject() is not Node2D fx)return null;
        fx.Name=name;
        fx.SetMeta("hiro_duet",true);
        fx.Set("extra_sparks",Settings.EnableFlashes);
        return fx;
    }
    internal static Node2D Companion(Node2D rootNode,string clip,float scale,bool mirror,Vector2 pos)
    {
        EnsureCompanion();
        var spine=(Node2D)ClassDB.Instantiate("SpineSprite").AsGodotObject()!;
        try{
            spine.Name="Ema";
            spine.Set("skeleton_data_res",Partner??throw new InvalidOperationException("Ema.skel"));
            spine.Position=pos;spine.Scale=new Vector2(mirror?-scale:scale,scale);
            rootNode.AddChild(spine);
            var player=new MegaSprite(spine);
            var state=player.GetAnimationState();
            state.SetAnimation(clip);
            return spine;
        }catch{spine.QueueFree();throw;}
    }
}

[HarmonyPatch(typeof(NGame),nameof(NGame._Ready))]
internal static class PairAfterLoad
{
    static void Prefix()=>Duet.HookCards();
}

[HarmonyPatch(typeof(RelicModel),nameof(RelicModel.Icon),MethodType.Getter)]
internal static class BloomIcon
{
    static void Postfix(RelicModel __instance,ref Texture2D __result){
        if(Duet.Relic(__instance,0) is {} img)__result=img;
    }
}

[HarmonyPatch(typeof(RelicModel),nameof(RelicModel.BigIcon),MethodType.Getter)]
internal static class BloomBig
{
    static void Postfix(RelicModel __instance,ref Texture2D __result){
        if(Duet.Relic(__instance,1) is {} img)__result=img;
    }
}

[HarmonyPatch(typeof(RelicModel),nameof(RelicModel.IconOutline),MethodType.Getter)]
internal static class BloomOutline
{
    static void Postfix(RelicModel __instance,ref Texture2D __result){
        if(Duet.Relic(__instance,2) is {} img)__result=img;
    }
}
