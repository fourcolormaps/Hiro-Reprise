using Godot;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace HiroIronclad;

internal static partial class SignatureEffects
{
    // The power renderer is optional. A bad resource cannot disable attacks or skills.
    private static GDScript? _powerScript;
    internal static bool HasPowers=>_powerScript!=null;

    private static Node2D? PowerLayer(PowerVisualContext actor,string key,string layer,float rate,float cue,
        float end,bool upgraded,Control? aim,int index)
    {
        var room=NCombatRoom.Instance;
        if(_powerScript==null || room==null || !actor.IsLive || !PowerMoves.Effects)return null;
        if(_powerScript.New().AsGodotObject() is not Node2D fx)return null;
        try
        {
            fx.Name="HiroPower"+layer+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
            fx.SetMeta("hiro_power",layer+"/"+key);
            Stamp(fx,layer=="echo"?"echo":"power");
            fx.Call("configure_power",actor.Sprite,key,layer,Skin(actor),rate,cue,end,upgraded,
                aim==null?default(Variant):(Variant)aim,index);
            if(layer=="back")
            {
                // SpineSprite draws its mesh surfaces as children. Use an earlier
                // sibling at the same Z, keeping the room's own depth intact.
                var parent=actor.Sprite.GetParent();
                fx.ZIndex=actor.Sprite.ZIndex;
                parent.AddChild(fx);
                parent.MoveChild(fx,actor.Sprite.GetIndex());
            }
            else room.CombatVfxContainer.AddChild(fx);
            return fx;
        }
        catch{fx.QueueFree();throw;}
    }

    internal static Node2D? Power(PowerVisualContext actor,CastBeat beat,CardPlay play,float rate)
    {
        if(!PowerMoves.Effects)return null;
        var hero=PowerLayer(actor,beat.Phase,"cast",rate,beat.Cue,beat.End,play.Card.IsUpgraded,null,0);
        if(hero==null)return null;
        actor.FrameLight(hero,play.Card.Id.Entry,Skin(actor),"power",null,default,0,0);
        actor.RememberPowerCast(hero,play);
        if(beat.Phase is "power_mantle" or "power_inferno" or "power_embrace" or "power_crown" or "power_stone" or "power_anchor" or "power_inflame" or "power_bastion")
        {
            var backdrop=PowerLayer(actor,beat.Phase,"back",rate,beat.Cue,beat.End,play.Card.IsUpgraded,null,0);
            if(backdrop!=null)actor.FrameLight(backdrop,play.Card.Id.Entry,Skin(actor),"back",null,default,0,0);
        }
        return hero;
    }

    internal static Node2D? Reaction(PowerVisualContext actor,string key,float rate,Creature? target,CardModel? card,int index)
    {
        var room=NCombatRoom.Instance;
        if(room==null||!actor.IsLive)return null;
        Control? aim=null;
        if(target!=null)
        {
            var victim=room.GetCreatureNode(target);
            if(victim==null||!GodotObject.IsInstanceValid(victim)||!victim.IsInsideTree())return null;
            aim=victim.Hitbox;
        }
        else if(actor.Mine && room.Ui is { } ui)
        {
            if(key=="pyre")aim=ui.EnergyCounterContainer;
            else if(key=="embrace" && card!=null)aim=ui.Hand?.GetCard(card);
            else if(key=="glass")aim=ui.ExhaustPile;
        }
        if(aim!=null&&(!GodotObject.IsInstanceValid(aim)||!aim.IsInsideTree()))aim=null;
        float duration=key switch{
            "crown_reveal"=>.76f,"embrace" or "pyre" or "vicious"=>.47f,
            "cruelty" or "juggle_pip"=>.255f,"inferno"=>.41f,"mantle"=>.53f,
            "stampede"=>.37f,"glass" or "anchor"=>.38f,_=>.44f};
        return PowerLayer(actor,key,"echo",rate,0,duration,false,aim,index);
    }
}

internal sealed partial class PowerVisualContext
{
    private Node2D? _recentPower;
    private Type? _recentPowerType;
    private readonly List<(string Key,Creature? Target,Node2D Visual,ulong Frame)> _responses=[];
    private static bool ValidLayer(Node2D? n)=>n!=null && GodotObject.IsInstanceValid(n) &&
        n.IsInsideTree() && !n.IsQueuedForDeletion();
    internal void RememberPowerCast(Node2D visual,CardPlay play)
    {
        _recentPower=visual;_recentPowerType=play.Card.GetType();
    }
    internal bool ShowingPower(Type type)=>_recentPowerType==type && ValidLayer(_recentPower);
    internal bool ShowedResponse(string key,ulong frame)
    {
        foreach(var r in _responses)
            if(r.Frame==frame && r.Key==key && ValidLayer(r.Visual))return true;
        return false;
    }
    private void EndResponses()
    {
        foreach(var live in _responses)if(ValidLayer(live.Visual))live.Visual.QueueFree();
        _responses.Clear();_recentPower=null;_recentPowerType=null;
    }
    // A burst of exhaust events feeds a single shield and a single trail.
    // Calling the renderer a second time does not reset its clock or queue work.
    internal bool Respond(string key,Creature? target=null,CardModel? card=null,int index=0)
    {
        try
        {
            if(!PowerMoves.Respond || !IsLive)return false;
            if(key=="embrace")Duet.Try("blossom",EmbraceBlossom);
            var rate=SignatureMoves.Rate;
            if(rate>2 || Current() is "die" or "relaxed_loop")return false;
            for(int i=_responses.Count-1;i>=0;i--)
            {
                var q=_responses[i];
                if(!ValidLayer(q.Visual)){_responses.RemoveAt(i);continue;}
                if(q.Key!=key||q.Target!=target)continue;
                if(q.Visual.Call("accent",index).AsBool())
                {
                    _responses[i]=(key,target,q.Visual,Engine.GetProcessFrames());
                    return true;
                }
            }
            // Allow one mark per enemy, with a finite budget even in custom rooms.
            if(_responses.Count >= (rate>1?8:12))return false;
            var fx=SignatureEffects.Reaction(this,key,rate,target,card,index);
            if(fx==null)return false;
            EaseResponse(fx,target);
            _responses.Add((key,target,fx,Engine.GetProcessFrames()));
            return true;
        }
        catch(Exception e){SignatureEffects.Warn(e);return false;}
    }
}
