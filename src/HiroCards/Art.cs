using System.Text.Json;
using MegaCrit.Sts2.Core.Modding;
using System.Runtime.CompilerServices;
using Godot;
using MegaCrit.Sts2.addons.mega_text;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Models;

namespace HiroCards;

internal sealed class Options
{
    public string CardArtStyle {get;set;} = "Simple";
    public bool Enabled {get;set;} = true;
    public bool DeferToCardPacks {get;set;} = true;
    public bool SpecialFrames {get;set;} = true;
    public bool UpgradeShine {get;set;} = true;
    public string[] VanillaCards {get;set;} = [];
}
internal sealed record LineHints(int[]? Base = null, int[]? Up = null);
internal sealed record Entry(string Frame, float Down, string? Special = null, LineHints? Zhs = null);

internal static partial class Catalog
{
    internal static readonly string Root=Path.GetDirectoryName(typeof(Init).Assembly.Location)!;
    internal static readonly Options Settings=Read("settings.json",new Options());
    private static readonly Dictionary<string,Entry> All=Read("cards.json",new Dictionary<string,Entry>());
    private static readonly Dictionary<string,Texture2D?> Textures=new();
    // Only our own Simple paintings live here. Never retain all 90 full-size
    // mip chains merely because the library once visited their page.
    private const int RecentLimit=16;
    private static readonly LinkedList<string> RecentArt=new();
    internal static void RememberPainting(string key){
        if(RecentArt.First?.Value!=key){
            RecentArt.Remove(key);
            RecentArt.AddFirst(key);
        }
        TrimPaintings();
    }
    internal static void TrimPaintings(){
        if(stopped||RecentArt.Count<=RecentLimit)return;
        for(var link=RecentArt.Last;link!=null&&RecentArt.Count>RecentLimit;){
            var cursor=link;
            link=link.Previous;
            var key=cursor.Value;
            if(!Textures.TryGetValue(key,out var old)||old==null){RecentArt.Remove(cursor);continue;}
            // Cards visible simultaneously are pinned even above the budget.
            if(WindowPortrait.InUse(old))continue;
            RecentArt.Remove(cursor);
            Textures.Remove(key);
            old.Dispose();
        }
    }
    private sealed record Assets(string Key,Texture2D Rim,Texture2D Paint);
    private static readonly Dictionary<string,Assets?> Resolved=new(StringComparer.Ordinal);
    // Check loaded manifests only. Installed but disabled packs (or a manager on
    // its own) must not switch off Hiro's art. Re-evaluate after startup.
    private static bool? defer;
    internal static bool CanFollow
    {
        get {
            if (defer is null) FindConflicts();
            return Settings.Enabled && defer != true;
        }
    }
    internal static void FindConflicts(){
        defer=SkinFollow.ManagerBlocksRole();
        if(defer==true){
            GD.Print("[HiroCards] Skin Manager disabled the Hiro role. Keeping the selected skin's cards.");
            return;
        }
        if(!Settings.Enabled||!Settings.DeferToCardPacks)return;
        foreach(var mod in ModManager.GetLoadedMods()){
            var m=mod.manifest;
            if(m?.id==null||!Version.TryParse(m.id,out _)||
               m.description?.Contains("CardArtEditor",StringComparison.OrdinalIgnoreCase)!=true)continue;
            defer=true;
            GD.Print("[HiroCards] Giving display priority to loaded CardArtEditor pack "+m.id+" for this session.");
            break;
        }
    }
    private static readonly LinkedList<(string Id,Texture2D Texture)> Details=new();
    private static readonly HashSet<string> Excluded=new(Settings.VanillaCards??[],StringComparer.OrdinalIgnoreCase);
    internal static readonly ConditionalWeakTable<NCard,Face> Views=new();
    static T Read<T>(string filename,T fallback) where T:class
    {
        try{
            var store=MegaCrit.Sts2.Core.Modding.ModStorage.For("HiroCards");
            // User overrides take priority. Never let preferences replace the
            // immutable 90-card catalog shipped with the mod.
            string? json=filename=="settings.json" && store.Exists(filename)
                ?store.ReadText(filename)
                :store.ModFolderFileExists(filename)?store.ReadModFolderText(filename):null;
            if(json==null)return fallback;
            return JsonSerializer.Deserialize<T>(json,
                new JsonSerializerOptions{PropertyNameCaseInsensitive=true})??fallback;
        }
        catch(Exception ex){GD.PushWarning($"[HiroCards] {filename} {ex.Message}");return fallback;}
    }
    static bool watching,stopped;
    static void Shutdown()
    {
        if(stopped)return;
        stopped=true;
        Thumbnails.Close();Resolved.Clear(); WindowPortrait.Clear();
        foreach(var pair in Views)pair.Value.Unload();
        Views.Clear(); Tracked.Clear(); Samples.Clear();
        foreach(var item in Details)item.Texture.Dispose();
        Details.Clear();
        foreach(var item in Textures.Values)item?.Dispose();
        Textures.Clear();RecentArt.Clear();
        Gilt.Shader.Dispose();
    }
    internal static Texture2D? Load(string relative, int maxWidth, bool cache=true, bool landscape=false, bool hand=false)
    {
        var key=hand?"hand:"+relative:relative;
        if(cache&&Textures.TryGetValue(key,out var previous))return previous;
        Texture2D? result=null;
        try{
            var path=Path.Combine(Root,relative);
            var packed=cache&&(!landscape||hand)&&File.Exists(path)?Thumbnails.Open(path,maxWidth,hand):null;
            using var im=packed??new Image();
            if((packed!=null||File.Exists(path)&&im.Load(path)==Error.Ok)&&!im.IsEmpty()&&
                (landscape ? im.GetWidth()>im.GetHeight() : im.GetWidth()<im.GetHeight())){
                if(im.GetWidth()>maxWidth){
                    int height=(int)Math.Round((double)maxWidth*im.GetHeight()/im.GetWidth());
                    im.Resize(maxWidth,height,Image.Interpolation.Bilinear);
                }
                im.GenerateMipmaps();
                var texture=ImageTexture.CreateFromImage(im);
                // Keep the layout size native even in a full-bleed ancient frame.
                if(hand&&packed!=null)texture.SetSizeOverride(im.GetSize()*2);
                result=texture;
            }
        }
        catch(Exception ex){GD.PushWarning($"[HiroCards] {ex.Message}");}
        if(result==null)GD.PushWarning($"[HiroCards] No valid {relative}. Keeping original.");
        if(cache)Textures[key]=result;
        return result;
    }
    internal static Texture2D? Detail(string id)
    {
        for(var link=Details.First;link!=null;link=link.Next){
            if(link.Value.Id!=id)continue;
            Details.Remove(link);Details.AddFirst(link);return link.Value.Texture;
        }
        var chosen=ArtPath(id);
        var tex=Load(chosen,1060,false)??(chosen!=SoloPath(id)?Load(SoloPath(id),1060,false):null);
        if(tex!=null){
            Details.AddFirst((id,tex));
            if(Details.Count>4){
                Details.Last!.Value.Texture.Dispose();
                Details.RemoveLast();
            }
        }
        return tex;
    }
    internal static string PortraitPath(string key) => Path.Combine("art",key.ToLowerInvariant()+".png");
    // The public loose folder is unambiguous to Skin Changer. Full-card
    // paintings have names outside the card ID namespace, with their own cache.
    internal static string SoloPath(string key) => Path.Combine("classic","hiro."+key.ToLowerInvariant()+".png");
    [MethodImpl(MethodImplOptions.NoInlining)]
    internal static string ArtPath(string key) => Duos.TryGetValue(key,out var painting)?painting:SoloPath(key);
    internal static void Refresh(NCard view,bool inspect=false)
    {
        if(stopped||!view.IsNodeReady())return;
        Views.TryGetValue(view,out Face? face);
        try{
            if(defer is null)FindConflicts();
            if(view.Visibility!=ModelVisibility.Visible || view.Model is not { } model ||
                model.Id.Category!="CARD" || !All.TryGetValue(model.Id.Entry,out Entry? spec))
            { Forget(view); return; }
            string id=model.Id.Entry;
            bool sample=Samples.TryGetValue(view,out var sampleStyle);
            if(!sample){
                Tracked.GetValue(view,static _=>new Present()).Inspect=inspect;
                if(!Settings.Enabled||defer==true||Excluded.Contains(id)||Style=="Vanilla"||!SkinFollow.UseFrame(model))
                { Release(view); return; }
            }
            var style=sample?sampleStyle:Style;
            if(style=="Vanilla"){Release(view);return;}
            if(!watching&&view.IsInsideTree()){
                view.GetTree().Root.TreeExiting+=Shutdown;
                watching=true;
            }
            if(style=="Simple"){
                face?.Release();
                if(PortraitLayout.TryGet(id,out var fit))WindowPortrait.Show(view,id,fit,inspect);
                else WindowPortrait.Release(view);
                return;
            }
            WindowPortrait.Release(view);
            // Cache the frame and small full-card image until the next artwork change.
            if(!Resolved.TryGetValue(id,out var image)){
                var baseFrame=spec.Frame;
                if(baseFrame is not ("A" or "B" or "D")){face?.Release();return;}
                var key=Settings.SpecialFrames&&spec.Special!=null&&Path.GetFileName(spec.Special)==spec.Special?spec.Special:baseFrame;
                var rim=Load(Path.Combine("frames",key+".png"),1060)??Load(Path.Combine("frames",baseFrame+".png"),1060);
                var chosen=ArtPath(id);
                var art=Load(chosen,420)??(chosen!=SoloPath(id)?Load(SoloPath(id),420):null);
                Resolved[id]=image=art==null||rim==null?null:new Assets(key,rim,art);
            }
            if(image==null){face?.Release();return;}
            face??=Views.GetValue(view,x=>new Face(x));
            face.Show(id,spec,image.Key,image.Rim,image.Paint,inspect,model.IsUpgraded);
        }
        catch(Exception e){
            Release(view);
            GD.PushWarning("[HiroCards] Original card kept: "+e.Message);
        }
    }
    internal static void Release(NCard row){
        WindowPortrait.Release(row);
        if(Views.TryGetValue(row,out var face))face.Release();
    }
}

// Match the approved crops inside the game's normal 250 x 190 portrait.
// Keep the model, frame, title and type plaque completely native. Track the
// initial transform so updates never compound, even while a card is upgraded.
internal sealed class WindowPortrait
{
    static readonly ConditionalWeakTable<NCard,WindowPortrait> Active=new();
    readonly TextureRect node;
    readonly Vector2 position,scale;
    readonly TextureRect.ExpandModeEnum expand;
    readonly TextureRect.StretchModeEnum stretch;
    readonly CanvasItem.TextureFilterEnum filter;
    Texture2D? original, applied;
    bool detailed;

    WindowPortrait(TextureRect target){
        node=target;
        position=node.Position; scale=node.Scale;
        expand=node.ExpandMode; stretch=node.StretchMode; filter=node.TextureFilter;
    }
    internal static void Show(NCard card,string id,Vector4 fit,bool inspect){
        bool ancient=PortraitLayout.IsAncient(id);
        var n=card.GetNode<TextureRect>(ancient?"%AncientPortrait":"%Portrait");
        if(Active.TryGetValue(card,out var old)&&old.node!=n)Release(card);
        var state=Active.GetValue(card,_=>new WindowPortrait(n));
        if(n.Texture!=state.applied)state.original=n.Texture;
        // Use a mipmapped copy for the hand. Skin Changer reads the same PNGs
        // for the inspector and when a card moves to the play queue.
        var path=Catalog.PortraitPath(id);
        // The inspector may refresh again before the card is recycled. Never
        // demote a detailed view to the hand size during this interval.
        state.detailed|=inspect;
        bool hand=!state.detailed;
        var tex=Catalog.Load(path,ancient?1060:1448,landscape:!ancient,hand:hand);
        if(tex==null){ Release(card);return; }
        state.applied=tex;
        Catalog.RememberPainting(hand?"hand:"+path:path);
        if(ancient){
            // Leave the game's full-bleed canvas mask, ancient frame, gradient,
            // banner, plaque and their transforms entirely under NCard's control.
            n.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
            n.Texture=tex;
            return;
        }
        var factor=new Vector2(fit.X,fit.Y);
        var offset=new Vector2(fit.Z,fit.W);
        n.ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize;
        n.StretchMode=factor==Vector2.One?TextureRect.StretchModeEnum.KeepAspectCovered:TextureRect.StretchModeEnum.Scale;
        n.TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps;
        n.Scale=state.scale*factor;
        n.Position=state.position+offset-n.PivotOffset*(state.scale-n.Scale);
        n.Texture=tex;
    }
    internal static void RestoreVisible(NCard card,TextureRect target){
        if(Active.TryGetValue(card,out var s)&&s.node==target&&s.applied!=null&&
            GodotObject.IsInstanceValid(s.applied))target.Texture=s.applied;
    }
    internal static bool InUse(Texture2D tex){
        foreach(var pair in Active){
            var s=pair.Value;
            if((s.applied==tex||s.original==tex)&&GodotObject.IsInstanceValid(s.node))return true;
        }
        return false;
    }
    internal static void Release(NCard card){
        if(!Active.TryGetValue(card,out var state))return;
        Active.Remove(card);
        var n=state.node;
        if(!GodotObject.IsInstanceValid(n))return;
        if(n.Texture==state.applied && (state.original==null||GodotObject.IsInstanceValid(state.original)))n.Texture=state.original;
        n.Scale=state.scale;n.Position=state.position;
        n.ExpandMode=state.expand;n.StretchMode=state.stretch;n.TextureFilter=state.filter;
        Catalog.TrimPaintings();
    }
    internal static void Clear()=>Active.Clear();
}

internal sealed class Face
{
    private readonly record struct Original(Control Node,Vector2 Position,Vector2 Scale)
    {
        internal Original(Control c):this(c,c.Position,c.Scale){}
        internal void Reset(){Node.Scale=Scale;Node.Position=Position;}
    }
    readonly TextureRect layer, frame, energy;
    readonly NinePatchRect plaque;
    readonly Label title, cost, kind;
    readonly Vector2 costScale;
    Vector2 energyCenter;
    bool originalKindColor;
    Color kindColor;
    readonly RichTextLabel text;
    readonly ShaderMaterial surface;
    readonly CanvasItem[] muted;
    readonly Original[] controls;
    readonly Color[] stored;
    readonly Control ancientBanner;
    Color bannerColor;
    bool active, large;
    float lastShine=-1,lastFade=-1;
    string? current, currentRim;
    Vector2 originalTextSize;
    string? scheduledText;
    int[]? hint;
    int? savedCeiling;
    public Face(NCard v)
    {
        frame=v.GetNode<TextureRect>("%Frame");
        title=v.GetNode<Label>("%TitleLabel");
        energy=v.GetNode<TextureRect>("%EnergyIcon");
        cost=v.GetNode<Label>("%EnergyLabel");
        plaque=v.GetNode<NinePatchRect>("%TypePlaque");
        kind=v.GetNode<Label>("%TypeLabel");
        text=v.GetNode<RichTextLabel>("%DescriptionLabel");
        ancientBanner=v.GetNode<Control>("%AncientBanner");
        muted=[frame,energy,plaque,v.GetNode<CanvasItem>("%TitleBanner"),v.GetNode<CanvasItem>("%PortraitBorder"),
            v.GetNode<CanvasItem>("%Portrait"),v.GetNode<CanvasItem>("%AncientPortrait"),v.GetNode<CanvasItem>("%AncientBorder"),
            v.GetNode<CanvasItem>("%AncientTextBg")];
        stored=new Color[muted.Length];
        // EnergyLabel is center-anchored to EnergyIcon. Writing its position
        // while a pooled card is off-tree translates its anchors by half an
        // icon on the next entry. We only ever need to restore its scale.
        costScale=cost.Scale;
        controls=[new(title),new(energy),new(plaque),new(text)];
        surface=new ShaderMaterial{Shader=Gilt.Shader};
        layer=new TextureRect{Name="HiroFullCard",ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,
            StretchMode=TextureRect.StretchModeEnum.Scale,TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps,
            MouseFilter=Control.MouseFilterEnum.Ignore,Material=surface,Visible=false,FocusMode=Control.FocusModeEnum.None};
        v.Body.AddChild(layer);
        v.Body.MoveChild(layer,frame.GetIndex()+1);
    }
    static void Center(Control label,Vector2 center,float scale)
    {
        label.Scale=Vector2.One*scale;
        label.Position=center-(label.Size/2f-label.PivotOffset)*scale-label.PivotOffset;
    }
    static Color Hidden(Color c)=>new(c.R,c.G,c.B,0f);
    internal void Show(string id,Entry spec,string key,Texture2D rim,Texture2D art,bool detail,bool upgraded)
    {
        if(!active){
            originalTextSize=text.Size;
            for(int i=0;i<muted.Length;i++){stored[i]=muted[i].SelfModulate;muted[i].SelfModulate=Hidden(stored[i]);}
            bannerColor=ancientBanner.Modulate;
            ancientBanner.Modulate=Hidden(bannerColor);
            originalKindColor=kind.HasThemeColorOverride("font_color");
            kindColor=kind.GetThemeColor("font_color");
            active=true;
        }
        if(current!=id||currentRim!=key){
            current=id;currentRim=key;large=false;
            layer.Texture=rim;
            var rect=frame.GetRect();
            layer.Position=rect.Position;layer.Size=rect.Size;layer.PivotOffset=rect.Size/2;
            var (left,top,bottom,round)=spec.Frame switch{
                "A"=>(.041f,.048f,.030f,.090f), "B"=>(.041f,.049f,.045f,.052f),_=>(.031f,.028f,.021f,.028f)};
            surface.SetShaderParameter("edge",new Vector4(left,top,bottom,round));
            surface.SetShaderParameter("painting",art);
            surface.SetShaderParameter("drop",Math.Clamp(spec.Down,0,.12f));
            surface.SetShaderParameter("fit",art.GetWidth()/(float)art.GetHeight());
            var (x,y,h,ty)=spec.Frame switch{
                "A"=>(.122f,.090f,.102f,.949f),"B"=>(.110f,.088f,.081f,.946f),_=>(.118f,.087f,.083f,.948f)};
            energyCenter=rect.Position+rect.Size*new Vector2(x,y);
            Center(energy,energyCenter,1f);
            Center(plaque,rect.Position+rect.Size*new Vector2(.5f,ty),spec.Frame=="A"?.90f:1f);
            Center(title,rect.Position+rect.Size*new Vector2(.5f,h),spec.Frame=="A"?.84f:.745f);
            kind.AddThemeColorOverride("font_color",spec.Frame=="B"?new Color("cfefff"):new Color("ffdfa1"));
        }
        if(detail&&!large && Catalog.Detail(id) is { } full){
            surface.SetShaderParameter("painting",full);
            surface.SetShaderParameter("fit",full.GetWidth()/(float)full.GetHeight());
            large=true;
        }
        var scale=Vector2.One*(cost.Text.Length>1?.86f:1.06f);
        if(cost.Scale!=scale)cost.Scale=scale;
        // The game finishes fitting its font in a deferred callback. Remeasure
        // after that pass, once per text change, including dynamic combat values.
        string label=text.Text;
        var next=upgraded?spec.Zhs?.Up:spec.Zhs?.Base;
        if(scheduledText!=label||hint!=next){
            RestoreCeiling();
            scheduledText=label;
            hint=next;
            text.Size=new Vector2(Math.Max(257f,originalTextSize.X),originalTextSize.Y);
            Callable.From(FitDescription).CallDeferred();
        }
        LayoutText();
        float shine=upgraded&&Catalog.Settings.UpgradeShine?1f:0f;
        if(shine!=lastShine){surface.SetShaderParameter("shine",shine);lastShine=shine;}
        if(!layer.Visible)layer.Visible=true;
    }
    // Chinese soft wraps can leave a single glyph plus punctuation on its
    // own line. Fit the native control, never rewrite game text.
    bool HasShortTail(string content)
    {
        int start=0;
        for(int i=0;i<=content.Length;i++){
            if(i!=content.Length&&content[i]!='\n')continue;
            if(i-start>4&&text.GetCharacterLine(i-3)!=text.GetCharacterLine(i-1))return true;
            start=i+1;
        }
        return false;
    }
    static readonly float[] TextWidths=[265,245,234,223,211,198,272,251,239,217];
    void RestoreCeiling()
    {
        if(savedCeiling is {} old && text is MegaRichTextLabel rich)rich.MaxFontSize=old;
        savedCeiling=null;
    }
    // Optional per-card hints for measured Chinese line breaks. Length, width,
    // point size and line count only. All BBCode and numbers remain live.
    void TryBreaks(string s)
    {
        if(hint is not [var len, var width, var size, var lines] || len!=s.Length ||
           width is <144 or >266 || size is <16 or >21 || lines is <1 or >5 ||
           text is not MegaRichTextLabel rich || size<rich.MinFontSize || size>rich.MaxFontSize)return;
        var original=rich.Size;
        int max=rich.MaxFontSize;
        bool fits=false;
        try{
            rich.MaxFontSize=size;
            if(Math.Abs(original.X-width)<.01f&&rich.GetThemeFontSize("normal_font_size")!=size)
                rich.Size=new Vector2(width-1,original.Y);
            rich.Size=new Vector2(width,original.Y);
            fits=rich.GetLineCount()<=lines && rich.GetContentHeight()<=original.Y &&
                 rich.GetThemeFontSize("normal_font_size")>=size && !HasShortTail(s);
        }
        finally{
            // The game's queued auto-size may still run later this frame.
            if(fits)savedCeiling??=max;
            else{rich.MaxFontSize=max;rich.Size=original;}
        }
    }
    void FitDescription()
    {
        if(!active||!GodotObject.IsInstanceValid(text)||!text.IsInsideTree())return;
        Center(energy,energyCenter,1f);
        string s=text.GetParsedText();
        bool canFit=s.Length>4&&s.Any(c=>c>='\u4e00'&&c<='\u9fff');
        if(canFit)TryBreaks(s);
        if(canFit&&HasShortTail(s)){
            Vector2 first=text.Size;
            int lines=text.GetLineCount();
            int minFont=text.GetThemeFontSize("normal_font_size")-1;
            bool Acceptable()=>text.GetLineCount()<=lines&&text.GetContentHeight()<=first.Y&&
                text.GetThemeFontSize("normal_font_size")>=minFont&&!HasShortTail(s);
            bool fit=false;
            foreach(float w in TextWidths){
                text.Size=new Vector2(w,first.Y);
                if(Acceptable()){fit=true;break;}
            }
            // At some widths the game's auto-sizer grows by one point at
            // exactly the same instant the last word would have fit.
            if(!fit&&text is MegaRichTextLabel rich && minFont>=rich.MinFontSize){
                int ceiling=rich.MaxFontSize;
                try{
                    foreach(int pt in new[]{minFont+1,minFont}){
                        rich.MaxFontSize=Math.Min(ceiling,pt);
                        text.Size=new Vector2(pt==minFont?254:266,first.Y);
                        if(Acceptable()){fit=true;break;}
                    }
                }
                finally{rich.MaxFontSize=ceiling;}
            }
            if(!fit)text.Size=first;
        }
        LayoutText();
    }
    internal void Unload()
    {
        active=false;
        if(GodotObject.IsInstanceValid(layer)){
            layer.Texture=null;
            layer.Material=null;
            layer.QueueFree();
        }
        if(GodotObject.IsInstanceValid(surface)){
            surface.Shader=null;
            surface.Dispose();
        }
    }
    void LayoutText()
    {
        if(!active||!GodotObject.IsInstanceValid(text)||!GodotObject.IsInstanceValid(surface))return;
        float height=text.GetContentHeight();
        float scale=Math.Clamp(132f/Math.Max(1,height),.77f,.94f);
        float centerY=Math.Min(164f-height*scale/2f,Math.Clamp(123f-(height-60f)*.28f,108f,123f));
        Center(text,new Vector2(0,centerY),scale);
        float fade=height>100||text.GetLineCount()>=4?.456f:.568f;
        if(fade!=lastFade){surface.SetShaderParameter("fade",fade);lastFade=fade;}
    }
    internal void Release()
    {
        if(!active)return;
        active=false;large=false;current=null;currentRim=null;scheduledText=null;hint=null;
        RestoreCeiling();
        text.Size=originalTextSize;
        layer.Visible=false;
        layer.Texture=null;
        surface.SetShaderParameter("painting",default(Variant));
        for(int i=0;i<muted.Length;i++)muted[i].SelfModulate=stored[i];
        ancientBanner.Modulate=bannerColor;
        if(originalKindColor)kind.AddThemeColorOverride("font_color",kindColor);
        else kind.RemoveThemeColorOverride("font_color");
        foreach(var c in controls)c.Reset();
        cost.Scale=costScale;
    }
}
