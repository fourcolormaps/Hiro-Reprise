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
        UserFiles.Store.Load<GDScript>("fx/"+name+".gd")
        ?? throw new FileNotFoundException("Missing effect in HiroIronclad.pck", name);
    internal static void Init()
    {
        // The album can be opened even with all effects disabled. Game hooks
        // consult the current preferences at cast, hit and response time.
        try{_script=LoadScript("Combat");}
        catch(Exception e){ Warn(e); }
        if(_script!=null)
        {
            try{_powerScript=LoadScript("Powers");}
            catch(Exception e){Warn(e);}
        }
        try{_ribbons=LoadScript("CutIn");}
        catch(Exception e){Warn(e);return;}
        foreach(string kind in new[]{"Attack","Skill","Power"})
        {
            try
            {
                string family=kind.ToLowerInvariant();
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
    private static bool Allowed(string kind)
    {
        var opts=PowerVisualSystem.Settings;
        return kind switch { "skill"=>opts.EnableSkillCutIns && opts.EnableSkillMoves,
           "attack"=>opts.EnableAttackCutIns, "power"=>opts.EnablePowerCutIns,_=>false };
    }
    private static string Skin(PowerVisualContext actor) =>
        actor.Mode is HiroVisualState.WitchForm or HiroVisualState.WitchTransformation ? "witch" :
        actor.Mode==HiroVisualState.Strengthened ? "strength" : "default";
    private static Node2D? Create(PowerVisualContext actor,string art,string phase,int beat,float speed,
        bool impact, Vector2 center,Vector2 foot,float width)
    {
        if(_script is null || !actor.IsLive)return null;
        var fx=_script.New().AsGodotObject() as Node2D;
        if(fx==null)return null;
        try
        {
            fx.Name=(impact ? "HiroImpact" : "HiroRelease")+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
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
    internal static Node2D? Skill(PowerVisualContext actor,CastBeat beat,CardPlay play,float speed)
    {
        var room=NCombatRoom.Instance;
        if(_script==null||room==null||!actor.IsLive)return null;
        var fx=_script.New().AsGodotObject() as Node2D;
        if(fx==null)return null;
        try
        {
            fx.Name="HiroSkill"+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
            var victim=play.Target!=null && !play.Target.IsDead ? room.GetCreatureNode(play.Target) : null;
            var hit=victim?.Hitbox;
            int cards=0;
            if(beat.Phase is "skill_stoke" or "skill_wind")
                cards=PileType.Hand.GetPile(play.Player).Cards.Count(x=>beat.Phase=="skill_stoke" || x.Type!=CardType.Attack);
            fx.Call("configure_skill",actor.Sprite,beat.Phase,Skin(actor),speed,beat.Cue,beat.End,
                play.Card.IsUpgraded,hit==null?default(Variant):(Variant)hit,Math.Min(cards,8));
            fx.Set("reprise_grade",Duet.Settings.EffectTier);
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
            if(_ribbons==null || !opts.EnableSignatureMoves || !opts.EnableCutIns || !opts.EnableCardEffects ||
               speed>2 || (speed>1 && !opts.EnableFastCutIns) || !Allowed(kind) ||
               !Portraits.TryGetValue(kind,out var image) || !actor.IsLive || !actor.Mine)return;
            var room=NCombatRoom.Instance;
            if(room==null|| !actor.MayShowPanel(kind))return;
            if(_ribbons.New().AsGodotObject() is not Node2D fx)return;
            try
            {
                fx.Name="HiroCutIn"+fx.GetInstanceId();
                fx.SetMeta("hiro_cut_in",true);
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
