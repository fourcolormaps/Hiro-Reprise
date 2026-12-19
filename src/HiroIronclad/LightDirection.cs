using Godot;
using MegaCrit.Sts2.Core.Commands.Builders;
using System.Runtime.CompilerServices;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Combat.History.Entries;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Rooms;

namespace HiroIronclad;

internal static partial class SignatureEffects
{
    // A cue is a snapshot, never a live card reference in a rendering script.
    // Don't evaluate modifiers, calculate damage, consume game RNG or predict a kill.
    internal static int Measure(CardModel card,Creature? foe,PowerVisualContext actor)
    {
        int n=card switch
        {
            EvilEye or ForgottenRitual => card.Owner.Creature.CombatState is { } state ?
                CombatManager.Instance.History.Entries.OfType<CardExhaustedEntry>().Count(r=>r.Actor==card.Owner.Creature&&r.HappenedThisTurn(state)) : 0,
            // Combat-only copies count too. Stick to the current battle's card
            // collection and history, without invoking a damage calculation.
            PerfectedStrike => card.Owner.PlayerCombatState?.AllCards.Count(c=>c.Tags.Contains(CardTag.Strike))??0,
            Midnight => CombatManager.Instance.History.Entries.OfType<CardExhaustedEntry>().Count(),
            Rampage => actor.Fury(card),
            AshenStrike or PactsEnd => PileType.Exhaust.GetPile(card.Owner).Cards.Count,
            Whirlwind or Cascade => card.EnergyCost.CapturedXValue + (card is Cascade&&card.IsUpgraded ? 1 : 0),
            Stoke or FiendFire => PileType.Hand.GetPile(card.Owner).Cards.Count(c=>!ReferenceEquals(c,card)),
            SecondWind => PileType.Hand.GetPile(card.Owner).Cards.Count(c=>!ReferenceEquals(c,card)&&c.Type!=CardType.Attack),
            ExpectAFight or PrimalForce => PileType.Hand.GetPile(card.Owner).Cards.Count(c=>c.Type==CardType.Attack),
            BodySlam or DemonicShield => actor.CrystalCharge,
            Dismantle or MoltenFist or Bully or Dominate => foe?.GetPowerAmount<VulnerablePower>()??0,
            _ => 0
        };
        return Math.Clamp(n,0,64);
    }
    // Legal zero-result plays have no normal attacker callback. Only retain
    // a weak note for the duration of an actual play. Any attack beat wins,
    // including a modified X or a bonus attack granted by another effect.
    private sealed record Waiting(CardPlay Play,int Amount);
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<CardModel,Waiting> _noBeat=new();
    internal static void ObserveCost(CardPlay play,PowerVisualContext actor)
    {
        if(play.Card is not (PactsEnd or Whirlwind or FiendFire) || !actor.IsLive ||
           !PowerVisualSystem.Settings.AttackLight || SignatureMoves.Rate>2)return;
        _noBeat.Remove(play.Card);
        var amount=Measure(play.Card,null,actor);
        bool empty=play.Card is PactsEnd pact ? amount<pact.DynamicVars.Cards.IntValue : amount==0;
        if(empty)_noBeat.Add(play.Card,new(play,amount));
    }
    internal static void CommandStarted(CardModel card)
    {
        if(card is PactsEnd or Whirlwind or FiendFire)_noBeat.Remove(card);
    }
    internal static void EndCost(CardPlay play)
    {
        var card=play.Card;
        if(card is Rampage){
            if(PowerVisualSystem.Creatures.TryGetValue(play.Player.Creature,out var player)&&player.IsLive)
                player.FinishRampage(card);
            return;
        }
        if(card is not (PactsEnd or Whirlwind or FiendFire) ||
           !_noBeat.TryGetValue(card,out var note) || !ReferenceEquals(note.Play,play))return;
        _noBeat.Remove(card);
        if(!PowerVisualSystem.Settings.AttackLight||!PowerVisualSystem.Settings.EnableSignatureMoves||
           SignatureMoves.Rate>2 || NCombatRoom.Instance is not { } room ||
           !PowerVisualSystem.Creatures.TryGetValue(play.Player.Creature,out var actor) || !actor.IsLive)return;
        var fx=Illuminate(actor,null,card,"spent",null,SignatureMoves.Rate,.15f,0,note.Amount);
        if(fx==null)return;
        try{room.CombatVfxContainer.AddChild(fx);}catch{fx.QueueFree();throw;}
    }
    internal static Rect2 Bounds(Creature? who)
    {
        if(who==null||who.IsDead||NCombatRoom.Instance?.GetCreatureNode(who) is not { } node||
           !GodotObject.IsInstanceValid(node)||!node.IsInsideTree())return default;
        return node.Hitbox.GetGlobalRect();
    }

    // The authored figures share Combat's brushes. Only the 46 previously
    // unpainted cards use the standalone drawing path. The other 44 keep
    // the original renderer and receive form-specific accents on its clock.
    private static Node2D? Illuminate(PowerVisualContext actor,Node2D? original,CardModel card,string role,
        Creature? target,float rate,float cue,int beat,int amount,string? form=null,AsterBurst? series=null)
    {
        var id=card.Id.Entry;
        int kind=LightBook.Treatment(id);
        if(_script==null||kind==0||!actor.IsLive||!Duet.Settings.AllowsInk(role))return original;
        var rect=Bounds(target);
        bool hit=role=="hit";
        if(hit && rect.Size.X<1f)return original;
        Node2D? node=original??_script.New().AsGodotObject() as Node2D;
        if(node==null)return original;
        try
        {
            string skin=form??Skin(actor);
            if(original==null){
                node.Name="HiroLight"+node.GetInstanceId();
                node.SetMeta("hiro_signature_effect",true);
                Stamp(node,role);
                node.Call("configure",actor.Sprite,id,role,beat,skin,rate,hit,rect.GetCenter(),
                    new Vector2(rect.GetCenter().X,rect.End.Y),rect.Size.X,false);
                node.Set("reprise_grade",Duet.Settings.EffectTier);
            }
            node.Call("lumen_configure",id,role,original==null,kind==1,rect,amount,card.IsUpgraded,cue);
            if(hit && series!=null && target!=null && NCombatRoom.Instance?.GetCreatureNode(target) is { } anchor &&
                series.WaitForBlade(new(node,id,skin,anchor.GetInstanceId(),rect,amount,beat)))return node;
            actor.FrameLight(node,id,skin,role,hit?target:null,rect,amount,beat);
            return node;
        }
        catch
        {
            if(original==null)node.QueueFree();
            throw;
        }
    }
    internal static void PrimeAsh(PowerVisualContext actor,CardModel card,int ticket)
    {
        actor.EndPriming(false);
        if(card is not AshenStrike||!actor.IsLive||!actor.Mine||!PowerVisualSystem.Settings.AttackLight||
           SignatureMoves.Rate>2||NCombatRoom.Instance is not { } room||_script==null)return;
        var fx=Illuminate(actor,null,card,"gather",null,1f,.36f,0,Measure(card,null,actor));
        if(fx==null)return;
        try
        {
            room.CombatVfxContainer.AddChild(fx);
            actor.HoldPriming(fx,ticket);
        }
        catch{fx.QueueFree();throw;}
    }

    internal static Node2D? LitAttack(PowerVisualContext actor,CardModel card,string art,string phase,int beat,
        float speed,bool firstPlay,Creature? foe,bool hit,float delay,int amount,string skin,AsterBurst? series=null)
    {
        if(!actor.IsLive||_script==null||!Duet.Settings.AttackLight)return null;
        bool body=SignatureMoves.BodyOnly(art);
        if(body&&LightBook.Treatment(card.Id.Entry)!=2)return null;
        Node2D? fx=null;
        try
        {
            if(!body)fx=hit ? Impact(actor,foe!,art,phase,beat,speed) : Launch(actor,art,phase,beat,speed,firstPlay);
            if(!body&&fx==null)return null;
            return Illuminate(actor,fx,card,hit?"hit":"edge",foe,speed,delay,beat,amount,skin,series);
        }
        catch(Exception ex){Warn(ex);return fx;}
    }

    internal static Node2D? LitCast(PowerVisualContext actor,CastBeat beat,CardPlay play,float rate,bool power)
    {
        var room=NCombatRoom.Instance;
        if(_script==null||!actor.IsLive||room==null||!Duet.Settings.Allows(play.Card.Type))return null;
        var card=play.Card;
        var id=card.Id.Entry;
        int kind=LightBook.Treatment(id);
        if(kind==0)return null;
        int n=Measure(card,play.Target,actor);
        if(!power && kind==1)return Skill(actor,beat,play,rate,n);
        bool basePower=power&&kind==1;
        if(basePower&&!PowerMoves.Effects)return null;
        string skin=Skin(actor);
        var original=basePower?Power(actor,beat,play,rate):null;
        if(basePower&&(original==null||skin=="default"))return original;
        var fx=Illuminate(actor,null,card,power?(basePower?"aura":"power"):"spell",play.Target,rate,beat.Cue,0,n,skin);
        if(fx==null)return original;
        try
        {
            if(power)
            {
                var parent=actor.Sprite.GetParent();
                fx.ZIndex=actor.Sprite.ZIndex;
                parent.AddChild(fx);
                parent.MoveChild(fx,actor.Sprite.GetIndex());
                if(original==null)actor.RememberPowerCast(fx,play);
            }
            else room.CombatVfxContainer.AddChild(fx);
            return original??fx;
        }
        catch{fx.QueueFree();throw;}
    }
}

internal sealed partial class PowerVisualContext
{
    // One foreground, one back plate and one ornament per caster. A hit
    // owns the actual enemy hitbox, not a global timer shared by the party.
    // While its successor draws, only one brief, fading tail may survive.
    private sealed class RiseCount { internal int Count; }
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<CardModel,RiseCount> _rises=new();
    internal int Fury(CardModel card)=>Math.Min(5,_rises.GetOrCreateValue(card).Count);
    // Rampage grows once per finished play. Extra damage callbacks on the
    // same swing do not count. Independent copies own independent counters.
    internal void FinishRampage(CardModel card)=>_rises.GetOrCreateValue(card).Count++;
    private sealed class LightSlot
    {
        internal Node2D? Main,Tail;
        internal Vector2 At;
        internal float Radius;
        internal ulong Stamp;
        internal void Clear(){
            if(ValidLayer(Main))Main!.QueueFree();
            if(ValidLayer(Tail))Tail!.QueueFree();
            Main=Tail=null;
        }
        internal void Replace(Node2D? fresh)
        {
            if(Main==fresh)return;
            if(ValidLayer(Tail)){Tail!.Hide();Tail.QueueFree();}
            Tail=null;
            if(ValidLayer(Main))
            {
                var prev=Main!;
                prev.SetMeta("hiro_fading",true);
                if(Stamp==Engine.GetProcessFrames()){
                    prev.Hide();prev.QueueFree();
                }else{
                    Tail=prev;
                    // Bound to this one disposable node. Freeing it kills
                    // the tween, including on a room or skin change.
                    var tween=prev.CreateTween();
                    tween.TweenProperty(prev,"modulate:a",0f,SignatureMoves.Rate>1f?.045:.077)
                        .SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.Out);
                    tween.TweenCallback(Callable.From(prev.QueueFree));
                }
            }
            Main=fresh; Stamp=Engine.GetProcessFrames();
        }
    }
    private readonly LightSlot _lead=new(),_backlight=new(),_castLight=new();
    private readonly Dictionary<ulong,LightSlot> _lightHits=[];
    private Node2D? _priming;
    private int _primeTicket;
    internal void HoldPriming(Node2D fx,int ticket){_priming=fx;_primeTicket=ticket;}
    internal void EndPriming(bool confirmed,int? ticket=null)
    {
        if(ticket.HasValue&&ticket!=_primeTicket)return;
        if(ValidLayer(_priming))_priming!.Call("lumen_stop",confirmed);
        if(!confirmed)_priming=null;
    }
    // Hit boxes are deliberately larger than some enemies and smaller than
    // the artwork on others. Match Combat.gd's authored projection, then
    // reserve the space used by the individual figure, in world units.
    private float Footprint(string id,string form,Rect2 bounds)
    {
        float unit=Math.Clamp(Math.Abs(Sprite.GlobalScale.Y)/.3025f,.55f,1.45f);
        float zoom=unit*Math.Clamp(bounds.Size.X/(unit*180f),.82f,1.19f);
        int ink=id switch {
            "STOMP"=>186, "BREAKTHROUGH"=>151, "WHIRLWIND"=>142, "PACTS_END"=>130,
            "CONFLAGRATION"=>112, "THUNDERCLAP"=>123, "HOWL_FROM_BEYOND"=>123,
            "SWORD_BOOMERANG"=>112, _=>107
        };
        float shape=form=="witch"?1.24f:form=="strength"?1.115f:1f;
        return ink*shape*zoom+8f;
    }
    private void ReleaseLight()
    {
        _curtain=null;
        ChangeBurst();
        if(ValidLayer(_priming))_priming!.QueueFree();
        _priming=null;
        RetireMotifs();
        _lead.Clear();_backlight.Clear();_castLight.Clear();
        foreach(var h in _lightHits.Values)h.Clear();
        _lightHits.Clear();
    }
    internal void FrameLight(Node2D fx,string id,string form,string role,Creature? victim,Rect2 rect,int amount,int beat,ulong hitOwner=0)
    {
        fx.SetMeta("hiro_card",id);
        fx.SetMeta("hiro_face",form);
        fx.SetMeta("hiro_role",role);
        fx.SetMeta("hiro_charge",amount);
        fx.SetMeta("hiro_beat",beat);
        if(_composing is { } held&&role is "spell" or "power" or "back" or "aura"){
            held.Hold(fx,id,form,role,rect,amount,beat);
            return;
        }
        fx.AddToGroup("hiro_card_lights");
        GiveSpace(role);
        if(role=="gather")return;
        if(role=="edge"&&id=="ASHEN_STRIKE"&&ValidLayer(_priming))
        {
            fx.Set("lumen_stored",Math.Clamp(_priming!.Get("clock").AsSingle()/.36f,0f,1f));
            fx.Set("ash_age",_priming.Get("clock").AsSingle());
            fx.Set("seed_angle",_priming.Get("seed_angle").AsSingle());
            _priming.Call("lumen_handoff");_priming=null;
        }
        if(role=="aura"){_castLight.Replace(fx);return;}
        if(role=="back"){_backlight.Replace(fx);return;}
        if(role!="hit")
        {
            _lead.Replace(fx);
            _backlight.Replace(null);
            _castLight.Replace(null);
            return;
        }
        ulong key=hitOwner;
        if(key==0){
            if(victim==null || NCombatRoom.Instance?.GetCreatureNode(victim) is not { } node)return;
            key=node.GetInstanceId();
        }
        foreach(var prior in _lightHits.Where(p=>p.Key!=key&&!ValidLayer(p.Value.Main)&&!ValidLayer(p.Value.Tail)).Select(p=>p.Key).ToArray())
            _lightHits.Remove(prior);
        if(!_lightHits.TryGetValue(key,out var slot))_lightHits[key]=slot=new();
        slot.Replace(fx);
        slot.At=rect.GetCenter();
        slot.Radius=Footprint(id,form,rect);
        foreach(var pair in _lightHits)
        {
            var other=pair.Value;
            if(pair.Key==key||!ValidLayer(other.Main))continue;
            var delta=(slot.At-other.At).Abs();
            // A shallow stagger does not separate two shockwaves horizontally.
            // For vertical formations keep sufficient height to read the strike.
            float distance=Math.Max(delta.X,delta.Y*.92f);
            float factor=Math.Clamp(distance/(slot.Radius+other.Radius),.46f,1f);
            if(factor>.99f)continue;
            fx.Set("lumen_space",Math.Min(fx.Get("lumen_space").AsSingle(),factor));
            var otherFx=other.Main!;
            otherFx.Set("lumen_space",Math.Min(otherFx.Get("lumen_space").AsSingle(),factor));
        }
    }
    internal void EaseResponse(Node2D fx,Creature? target)
    {
        int live=_responses.Count(r=>ValidLayer(r.Visual)&&r.Target==target);
        bool busy=target==null?ValidLayer(_lead.Main):_lightHits.Values.Any(s=>ValidLayer(s.Main));
        if(busy||live>0)fx.Modulate=new Color(fx.Modulate,Math.Max(.32f,(busy?.64f:.87f)/(1f+.3f*live)));
    }
}
// The killing blow can end the history feed immediately. This builder
// hook is observation-only, after the actual native result is attached.
[HarmonyPatch(typeof(AttackCommand),nameof(AttackCommand.AddResultsInternal))]
internal static class ConfirmLight
{
    // Feed marks its own exact draw. The last victim can already have
    // left NCombatRoom by the time the builder confirms a fatal result.
    private sealed record Claim(WeakReference<Creature> Receiver,WeakReference<Node2D> Print);
    private static readonly ConditionalWeakTable<AttackCommand,Claim> Claims=new();
    internal static void Mark(AttackCommand command,Creature target,Node2D impact)
    {
        Claims.Remove(command);
        Claims.Add(command,new(new(target),new(impact)));
    }
    private static void Postfix(AttackCommand __instance)
    {
        try{
            if(!Claims.TryGetValue(__instance,out var mark))return;
            Claims.Remove(__instance);
            if(!mark.Receiver.TryGetTarget(out var receiver)||!mark.Print.TryGetTarget(out var hit)||
                !GodotObject.IsInstanceValid(hit)||hit.IsQueuedForDeletion()||
                __instance.Results.LastOrDefault() is not { } results)return;
            if(results.Any(r=>ReferenceEquals(r.Receiver,receiver)&&r.WasTargetKilled))
                hit.Set("lumen_fatal",true);
        }catch(Exception e){SignatureEffects.Warn(e);}
    }
}
