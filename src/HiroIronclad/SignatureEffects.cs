using Godot;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace HiroIronclad;

internal static partial class SignatureEffects
{
    private static GDScript? _script, _ribbons;
    internal static bool Available => _script!=null;
    private static readonly Dictionary<string,ImageTexture> Portraits=new();
    private static bool _warned;
    internal static void Warn(Exception e)
    {
        if(_warned)return;
        _warned=true;
        GD.PushWarning("[HiroIronclad] Optional card effect unavailable: "+e.Message);
    }
    private static Stream Open(string n) => typeof(ModEntry).Assembly.GetManifestResourceStream("HiroIronclad."+n)
        ?? throw new FileNotFoundException(n);
    // Each complete script is assembled at build time and shipped as plain
    // GDScript inside the manifest PCK. Never evaluate strings from the runtime.
    internal static GDScript LoadScript(string name) =>
        ResourceLoader.Load<GDScript>("res://HiroIronclad/fx/"+name+".gd")
        ?? throw new FileNotFoundException("Missing effect in HiroIronclad.pck", name);
    // Warm only enabled renderers, once on entry or when opting in. Free the
    // temporary node synchronously. It never joins the scene or receives ticks.
    internal static void Warm(GDScript? script,bool dust=false)
    {
        if(script?.New().AsGodotObject() is not Node node)return;
        try{if(node.HasMethod("prepare_ink"))node.Call("prepare_ink",dust);}
        finally{node.Free();}
    }
    internal static void Init(PowerVisualSettings? former=null)
    {
        var opts=Duet.Settings;
        if(!opts.HasCards)_script=null;
        else try{
            bool cold=_script==null;
            _script??=LoadScript("Combat");
            if(cold||former?.AttackLight!=opts.AttackLight)Warm(_script,opts.AttackLight);
        }catch(Exception e){Warn(e);}
        if(!opts.PowerLight)_powerScript=null;
        else if(_powerScript==null)try{
            _powerScript=LoadScript("Powers");Warm(_powerScript);
        }catch(Exception e){Warn(e);}
        if(!opts.AnyCut)_ribbons=null;
        else try{_ribbons??=LoadScript("CutIn");}catch(Exception e){Warn(e);}
        foreach(string kind in new[]{"Attack","Skill","Power"})
        {
            string family=kind.ToLowerInvariant();
            if(_ribbons==null||!opts.AllowsCut(family)){
                // The native node owns its own reference until queue_free runs.
                if(Portraits.Remove(family,out var gone))gone.Dispose();
                continue;
            }
            if(Portraits.ContainsKey(family))continue;
            try
            {
                using var image=Open(kind+"Portrait.png");
                byte[] png=new byte[image.Length];image.ReadExactly(png);
                using var decoded=new Image();
                if(decoded.LoadPngFromBuffer(png)!=Error.Ok)throw new InvalidDataException(kind+" portrait failed to load");
                decoded.GenerateMipmaps();
                Portraits[family]=ImageTexture.CreateFromImage(decoded);
            }
            catch(Exception e){ Warn(e); }
        }
    }
    internal static void Stamp(Node2D fx,string kind)
    {
        fx.AddToGroup("hiro_local_presentation");
        fx.SetMeta("hiro_local_kind",kind);
        fx.Set("extra_sparks",Duet.Settings.EnableFlashes);
    }
    internal static void Resync()
    {
        if(Engine.GetMainLoop() is not SceneTree tree)return;
        var s=Duet.Settings;
        foreach(var item in tree.GetNodesInGroup("hiro_local_presentation")){
            if(item is not Node2D fx||!GodotObject.IsInstanceValid(fx)||fx.IsQueuedForDeletion()||
                !fx.HasMeta("hiro_local_kind"))continue;
            string kind=fx.GetMeta("hiro_local_kind").AsString();
            bool keep=kind switch{
                "echo"=>s.PowerLight&&s.EnablePowerResponses,
                "cut-attack"=>s.AllowsCut("attack"),"cut-power"=>s.AllowsCut("power"),
                "cut-skill"=>s.AllowsCut("skill"),_=>s.AllowsInk(kind)};
            if(!keep){
                fx.ProcessMode=Node.ProcessModeEnum.Disabled;
                fx.QueueFree();
                continue;
            }
            fx.Set("extra_sparks",s.EnableFlashes);
            if(kind is "hit" or "edge" or "spent" or "gather"){
                if(!s.EnableAfterimages)fx.Set("echoes",false);
            }
        }
        if(!s.AttackLight||!s.EnableAfterimages)
            foreach(var ghost in tree.GetNodesInGroup("hiro_attack_ghosts"))
                if(GodotObject.IsInstanceValid(ghost)&&!ghost.IsQueuedForDeletion())ghost.QueueFree();
    }
    internal static string Skin(PowerVisualContext actor) =>
        actor.Mode is HiroVisualState.WitchForm or HiroVisualState.WitchTransformation ? "witch" :
        actor.Mode==HiroVisualState.Strengthened ? "strength" : "default";
    private static Node2D? Create(PowerVisualContext actor,string art,string phase,int beat,float speed,
        bool impact, Vector2 center,Vector2 foot,float width)
    {
        if(_script is null || !actor.IsLive || !Duet.Settings.AttackLight)return null;
        var fx=_script.New().AsGodotObject() as Node2D;
        if(fx==null)return null;
        try
        {
            fx.Name=(impact ? "HiroImpact" : "HiroRelease")+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
            Stamp(fx,impact?"hit":"edge");
            fx.Call("configure",actor.Sprite,art,phase,beat,Skin(actor),speed,impact,center,foot,width,
                PowerVisualSystem.Settings.EnableAfterimages);
            fx.Set("reprise_grade",Duet.Settings.EffectTier);
            if(art=="slam")fx.Set("block_charge",actor.CrystalCharge);
            return fx;
        }
        catch{fx.QueueFree();throw;}
    }
    internal static Node2D? Launch(PowerVisualContext actor,string art,string phase,int beat,float speed,bool firstPlay)
    {
        if(firstPlay && beat==0)Cut(actor,"attack",speed);
        return Create(actor,art,phase,beat,speed,false,Vector2.Zero,Vector2.Zero,0);
    }
    internal static Node2D? Impact(PowerVisualContext actor,Creature target,string art,string phase,int beat,float speed)
    {
        var node=NCombatRoom.Instance?.GetCreatureNode(target);
        if(node is null || !GodotObject.IsInstanceValid(node) || !node.IsInsideTree())return null;
        var hit=node.Hitbox.GetGlobalRect();
        return Create(actor,art,phase,beat,speed,true,hit.GetCenter(),
            new Vector2(hit.GetCenter().X,hit.End.Y),hit.Size.X);
    }
    internal static Node2D? Skill(PowerVisualContext actor,CastBeat beat,CardPlay play,float speed,int n)
    {
        var room=NCombatRoom.Instance;
        if(_script==null||room==null||!actor.IsLive||!Duet.Settings.SkillLight)return null;
        var fx=_script.New().AsGodotObject() as Node2D;
        if(fx==null)return null;
        try
        {
            fx.Name="HiroSkill"+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
            Stamp(fx,"spell");
            var victim=play.Target!=null && !play.Target.IsDead ? room.GetCreatureNode(play.Target) : null;
            var hit=victim?.Hitbox;
            int cards=0;
            if(beat.Phase is "skill_stoke" or "skill_wind")
                cards=PileType.Hand.GetPile(play.Player).Cards.Count(x=>beat.Phase=="skill_stoke" || x.Type!=CardType.Attack);
            fx.Call("configure_skill",actor.Sprite,beat.Phase,Skin(actor),speed,beat.Cue,beat.End,
                play.Card.IsUpgraded,hit==null?default(Variant):(Variant)hit,Math.Min(cards,8));
            fx.Set("reprise_grade",Duet.Settings.EffectTier);
            Illuminate(actor,fx,play.Card,"spell",play.Target,speed,beat.Cue,0,n);
            room.CombatVfxContainer.AddChild(fx);
            return fx;
        }
        catch{fx.QueueFree();throw;}
    }

    // No gameplay timers. Throttles belong to this actor, not to the global game or other players.
    // A later cast can never take over the art in a panel already on screen.
    internal static void Cut(PowerVisualContext actor,string kind,float speed)
    {
        try
        {
            var opts=PowerVisualSystem.Settings;
            if(_ribbons==null || !opts.AllowsCut(kind) ||
               speed>2 || (speed>1 && !opts.EnableFastCutIns) ||
               !Portraits.TryGetValue(kind,out var image) || !actor.IsLive || !actor.Mine)return;
            var room=NCombatRoom.Instance;
            if(room==null|| !actor.MayShowPanel(kind))return;
            if(_ribbons.New().AsGodotObject() is not Node2D fx)return;
            try
            {
                fx.Name="HiroCutIn"+fx.GetInstanceId();
                fx.SetMeta("hiro_cut_in",true);
                Stamp(fx,"cut-"+kind);
                fx.Call("configure",actor.Sprite,kind,image,speed>1 ? 1.42f : 1f);
                room.CombatVfxContainer.AddChild(fx);
                actor.RegisterPanel(kind,fx,speed>1);
            }
            catch{fx.QueueFree();throw;}
        }
        catch(Exception e){Warn(e);}
    }
}
internal sealed partial class PowerVisualContext
{
    private readonly Dictionary<string,ulong> _panelAfter=new();
    private ulong _nextPanel;
    private Node2D? _panel;
    internal bool MayShowPanel(string kind)
    {
        ulong now=Time.GetTicksMsec();
        return now>=_nextPanel && (!_panelAfter.TryGetValue(kind,out ulong due)||now>=due)
           && (_panel==null||!GodotObject.IsInstanceValid(_panel)||!_panel.IsInsideTree());
    }
    internal void RegisterPanel(string kind,Node2D panel,bool quick)
    {
        _panel=panel;
        ulong now=Time.GetTicksMsec();
        _nextPanel=now+(quick?650UL:900UL);
        _panelAfter[kind]=now+(ulong)PowerVisualSystem.Settings.CutInCooldownMs;
    }
}
