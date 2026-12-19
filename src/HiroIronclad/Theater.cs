using Godot;
using MegaCrit.Sts2.Core.DevConsole;
using MegaCrit.Sts2.Core.DevConsole.ConsoleCommands;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Nodes.Debug;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;
using MegaCrit.Sts2.Core.Models;
namespace HiroIronclad;

// The game discovers mod console commands through its normal type registry.
// The display owns its own animation state. No game action is enqueued.
public sealed class HiroConsoleCmd : AbstractConsoleCmd
{
    public override string CmdName=>"hiro";
    public override string Args=>"[清单编号 | 分幕名称 | settings | help | close]";
    public override string Description=>"打开希罗演出册。hiro recall 可直接预览死亡回溯，hiro settings 调整演出。";
    public override bool IsNetworked=>false;
    public override bool DebugOnly=>false;
    private static readonly string[] Names=["recall","fall","listen","ribbon","exhale","witch","gate1","gate2","gate3","final","perfect","tea","petal","doze","camp1","camp2","camp3","relics","duo","menu","home","promise","rain","music","judgment","nocturne","taunt","slam","fiend","bastion","energy","seal","map","health","settings","close","help"];
    public override CompletionResult GetArgumentCompletions(Player? player,string[] args)
        =>CompleteArgument(Names,[],args.FirstOrDefault()??"");
    public override CmdResult Process(Player? issuingPlayer,string[] args){
        string token=(args.FirstOrDefault()??"").ToLowerInvariant();
        token=token switch{
            "" or "02" or "2"=>"recall","01" or "1"=>"fall","04" or "4"=>"gate1","05" or "5"=>"final",
            "08" or "8"=>"listen","09" or "9"=>"witch","11"=>"rain","12"=>"camp1","13"=>"tea","16"=>"duo",
            "18"=>"perfect","20"=>"home","21"=>"energy","22"=>"seal","25"=>"map","28"=>"health",
            "30"=>"menu","31"=>"taunt","32"=>"slam","39"=>"fiend","46"=>"bastion","51"=>"relics","56"=>"music","59" or "60"=>"settings",_=>token};
        if(token=="help")return new CmdResult(true,Description+"\n可输入制作清单中的编号，例如 hiro 39。\n"+string.Join("  ",Names));
        if(!Names.Contains(token)||args.Length>1)return new CmdResult(false,"可用指令  hiro "+string.Join("  /  ",Names));
        // Wait until the native console has finished editing its current line.
        Callable.From(()=>Duet.Try("album",()=>{
            if(NDevConsole.IsConsoleVisible)NDevConsole.Instance.HideConsole();
            if(token=="close"){Edition.ClosePage("HiroBook");Edition.ClosePage("HiroTheater");return;}
            if(token=="settings")Edition.OpenFolio();
            else Edition.ShowAlbum(token);
        })).CallDeferred();
        return new CmdResult(true,"希罗演出册  ·  "+token+"   Esc 返回");
    }
}
internal static partial class Duet
{
    internal static Godot.Collections.Array Cabinet(){
        Brooches(true);
        var pile=new Godot.Collections.Array();
        foreach(var key in new[]{"BurningBlood","BlackBlood","Brimstone","CharonsAshes","DemonTongue","PaperPhrog","RedSkull","RuinedHelmet","SelfFormingClay"}){
            if(!collection.TryGetValue(key,out var pictures))continue;
            var relic=ModelDb.AllRelics.FirstOrDefault(q=>q.GetType().Name==key);
            string title=relic?.Title.GetFormattedText()??key;
            pile.Add(new Godot.Collections.Array{pictures[1],title});
        }
        return pile;
    }
}
internal static partial class Edition
{
    internal static void ShowAlbum(string key){
        var page=NewLeaf("HiroTheater")??throw new InvalidOperationException("演出册无法打开");
        try{
            page.TreeExiting+=()=>Duet.Try("close preview",()=>{
                StopListening(page);TrimBook();
                Duet.SyncArt();
            });
            page.Connect("cue",Callable.From<string,Control,float>((title,root,speed)=>{
                try{Project(page,title,root,speed);}
                catch(Exception e){
                    GD.PushWarning("[Reprise] Cannot load preview "+title+" • "+e.Message);
                    var msg=new Label{Text="这一幕需要完整的希罗资源包",HorizontalAlignment=HorizontalAlignment.Center,VerticalAlignment=VerticalAlignment.Center};
                    root.AddChild(msg);
                    msg.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
                }
            }));
            page.Call("open_album",key);
        }catch{ClosePage("HiroTheater");throw;}
    }
    private static void Project(Control sheet,string key,Control stage,float speed)
    {
        bool tune=key is "music" or "judgment" or "nocturne";
        if(!tune)StopListening(sheet);
        if(key=="relics"){
            sheet.Call("show_tokens",Duet.Cabinet());return;
        }
        Duet.EnsureCanvas();
        if(tune||key is "menu" or "duo" or "promise" or "rain" or "home"){
            string id=key switch {"duo" or "music"=>"salon","judgment"=>"menu","nocturne"=>"promise",_=>key};
            var texture=Texture(id=="home"?"../duet/homeward":id)??throw new InvalidDataException(id);
            var image=new TextureRect{Name="Painting",Texture=texture,
                MouseFilter=Control.MouseFilterEnum.Ignore,TextureFilter=CanvasItem.TextureFilterEnum.LinearWithMipmaps,
                ExpandMode=TextureRect.ExpandModeEnum.IgnoreSize,StretchMode=TextureRect.StretchModeEnum.KeepAspectCovered};
            stage.AddChild(image);
            image.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.FullRect);
            var motes=Duet.NewLayer("Atmosphere")!;
            image.AddChild(motes);
            motes.SetMeta("album",true);
            if(id=="home")motes.Call("first_light");
            else motes.Call("chapter",id,Opt.EffectTier);
            if(tune){
                string type=key=="music"?"walk":key=="judgment"?"boss":"witch";
                sheet.Call("player",Listen(sheet,type),Opt.MusicVolume);
            }
            return;
        }
        var lights=Duet.NewLayer("Footlights")!;
        stage.AddChild(lights);lights.Call("lights",speed);
        if(key is "energy" or "seal" or "map" or "health"){
            Instruments(sheet,stage,key,speed);
            return;
        }
        bool card=key is "taunt" or "slam" or "fiend" or "bastion";
        bool camp=key is "tea" or "petal" or "doze";
        bool duo=key is "recall" or "perfect" or "final";
        var place=new Node2D{Name="Dais",Position=new Vector2(duo?679:card&&key!="bastion"?313:552,520),Scale=Vector2.One*(camp?1.84f:card?1.34f:1.52f)};
        stage.AddChild(place);
        if(camp){
            int act=Math.Clamp(sheet.Get("visit_act").AsInt32(),1,3);
            Node2D lead,cast;
            if(act<3){
                place.Scale=Vector2.One*1.274f;
                float across=act==1?299:221;
                var ember=Duet.NewLayer("Fire")!;
                place.AddChild(ember);
                ember.Call("little_fire",act,speed);
                lead=(Node2D)ClassDB.Instantiate("SpineSprite").AsGodotObject()!;
                lead.Set("skeleton_data_res",SocialVisualAssets.Data??throw new InvalidDataException("HiroSocial"));
                lead.Name="Travel";
                lead.Scale=Vector2.One*.209f;
                lead.Position=new Vector2(-across,0);
                place.AddChild(lead);
                new MegaSprite(lead).GetAnimationState().SetAnimation((act==1?"overgrowth":"hive")+"_"+key+"_loop",true);
                lead.Call("set_time_scale",speed);
                cast=Duet.Companion(place,"camp_"+key+"_loop",.207f,true,new Vector2(across,0));
            }
            else lead=cast=Duet.Companion(place,"sit_"+key+"_loop",.207f,false,Vector2.Zero);
            cast.Call("set_time_scale",speed);
            var layer=Duet.NewLayer("Shimmer")!;
            place.AddChild(layer);
            layer.Call("stage_pair",lead,cast,true);
            layer.Call("story",act,key,Opt.EffectTier);
            layer.Set("tempo",speed);
            return;
        }
        var h=(Node2D)ClassDB.Instantiate("SpineSprite").AsGodotObject()!;
        h.Name="Hiro";
        h.Set("skeleton_data_res",ModEntry.HeroRig??throw new InvalidDataException("Hiro.skel"));
        h.Scale=Vector2.One*.3025f;
        place.AddChild(h);
        var actor=new MegaSprite(h);
        var player=actor.GetAnimationState();
        if(card){
            SignatureEffects.Rehearse(stage,place,h,key,speed);return;
        }
        bool witch=key=="witch";
        string clip=key switch{
             "final"=>"reprise_triumph","perfect"=>"reprise_smile","witch"=>"reprise_witch_vigil",_=>"reprise_"+key};
        if(!actor.HasAnimation(clip))throw new InvalidDataException(clip);
        if(witch){
            var sk=actor.GetSkeleton()!;
            sk.BoundObject.Call("set_skin_by_name","witch");
            foreach(string horn in new[]{"witch_horn_left","witch_horn_right"})sk.BoundObject.Call("set_attachment",horn,horn);
            player.SetAnimation("witch_aura_loop",true,1);
            player.SetAnimation("power_petals_cap_6",false,3);
        }
        h.Call("set_time_scale",speed);
        player.SetAnimation(clip,false);
        if(key!="fall")player.AddAnimation(witch?"witch_idle_loop":key is "final" or "perfect"?"reprise_still_loop":"idle_loop");
        Node2D Moment(string kind,bool behind=false,int size=1,bool special=false){
            var n=Duet.NewLayer("Test_"+kind)!;
            place.AddChild(n);
            if(behind)place.MoveChild(n,h.GetIndex());
            n.Call("configure",h,kind,speed,size,special,true,witch?3:0);
            n.Call("intensity",Opt.EffectTier);
            n.Set("tempo",speed);
            return n;
        }
        if(key=="fall"){Moment("rp_fall_shadow",true);Moment("rp_fall");}
        if(key=="recall"){
            Moment("rp_rewind",true);
            var layer=Moment("rp_reach",true);
            var flare=Moment("rp_catch");
            var e=Duet.Companion(layer,"catch",.164f,false,new Vector2(-208,3));
            e.Call("set_time_scale",speed);
            layer.Call("reunion",e);
            flare.Call("find_hands",e);
        }
        if(key.StartsWith("gate")){
            Moment("rp_gate",true,key[^1]-'0');
            Moment("rp_bell",false,key[^1]-'0');
        }
        if(key is "listen" or "ribbon" or "witch")Moment("rp_gesture",false,witch?3:key=="listen"?1:2);
        if(witch){Moment("rp_gaze");Moment("rp_aura",true);}
        if(key is "final" or "perfect"){
            bool perfect=key=="perfect";
            if(!perfect){
                var gleam=Moment("rp_final");
                gleam.Call("goal",new Vector2(122,-128));
            }
            var layer=Moment("rp_garden",true,perfect?1:2,perfect);
            var e=Duet.Companion(layer,perfect?"rush":"together_loop",.134f,!perfect,new Vector2(-160,1));
            e.Call("set_time_scale",speed);
            layer.Call("reunion",e);
            Moment("rp_win",false,perfect?1:2,perfect);
        }
    }
}
