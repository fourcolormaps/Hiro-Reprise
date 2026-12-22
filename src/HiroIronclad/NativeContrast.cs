using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Vfx;
namespace HiroIronclad;

// Whirlwind adds one room child between the start of this exact play
// and AttackCommand.Execute, synchronously. If another effect intervenes
// or the renderer is unavailable, leave all of the native wind alone.
internal static partial class SignatureEffects
{
    private sealed record WindMark(ulong Frame,ulong Layer,int Index);
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<CardPlay,WindMark> _wind=new();
    internal static void MarkWind(CardPlay play)
    {
        if(NCombatRoom.Instance?.CombatVfxContainer is not { } layer)return;
        _wind.Remove(play);
        _wind.Add(play,new(Engine.GetProcessFrames(),layer.GetInstanceId(),layer.GetChildCount()));
    }
    internal static void SettleWind(CardPlay? play)
    {
        if(play?.Card is not Whirlwind||!_wind.TryGetValue(play,out var mark))return;
        _wind.Remove(play);
        if(Engine.GetProcessFrames()!=mark.Frame||NCombatRoom.Instance?.CombatVfxContainer is not { } layer||
           layer.GetInstanceId()!=mark.Layer||layer.GetChildCount()!=mark.Index+1||
           layer.GetChild(mark.Index) is not NHorizontalLinesVfx lines||
           !lines.IsInsideTree()||lines.IsQueuedForDeletion())return;
        // The game's tween continues to control Modulate.A. SelfModulate
        // caps only the bright foreground streaks, not their timing.
        lines.SelfModulate=new Color(lines.SelfModulate,Math.Min(.205f,lines.SelfModulate.A));
    }
}

// Some cards create opaque full-body art outside the attack builder. Never
// search by type in a room. Match the spawning creature, exact card play and
// exact created instance. If the replacement isn't live, leave the scene alone.
internal sealed partial class PowerVisualContext
{
    private static void Recede(Node2D? stock,float opacity)
    {
        if(stock==null||!GodotObject.IsInstanceValid(stock)||stock.IsQueuedForDeletion()||stock.HasMeta("hiro_underlay"))return;
        stock.SetMeta("hiro_underlay",true);
        stock.Modulate=new Color(stock.Modulate,Math.Min(opacity,stock.Modulate.A));
    }
    // Only a matching instant Hiro print may dim the stock spark. The
    // factory runs after OnTarget, once per victim, in the same game frame.
    // Never suppress damage numbers, block sparks or unrelated effects.
    private sealed record SparkStamp(ulong Frame,WeakReference<Node2D> Print,int Index);
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<Creature,SparkStamp> StockSpark=new();
    internal static void MarkSpark(Creature target,Node2D mark,int beat)
    {
        if(!target.IsEnemy||!mark.IsInGroup("hiro_pending_beats"))return;
        StockSpark.Remove(target);
        StockSpark.Add(target,new(Engine.GetProcessFrames(),new(mark),beat));
    }
    // Flash draws one large Thorns badge per actual reflected hit. Only
    // merge repeats for this exact enemy on one instant frame, between
    // our own blade print and the matching native hit spark. Keep one
    // legible badge and leave its time, stack count and damage untouched.
    private sealed record RecoilBadge(ulong Frame,WeakReference<NPowerFlashVfx> First){
        internal int Count=1;
    }
    private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<Creature,RecoilBadge> Badges=new();
    internal static void ReflectedIcon(Creature target,NPowerFlashVfx icon)
    {
        if(!StockSpark.TryGetValue(target,out var mark)||mark.Frame!=Engine.GetProcessFrames()||
           !mark.Print.TryGetTarget(out var fx)||!ValidLayer(fx)||!fx.IsInGroup("hiro_pending_beats")||
           !PowerVisualSystem.Settings.AttackLight)return;
        if(!Badges.TryGetValue(target,out var seen)||seen.Frame!=mark.Frame){
            Badges.Remove(target);
            Badges.Add(target,new(mark.Frame,new(icon)));
            return;
        }
        // At this point the first icon may still be waiting for the
        // native deferred AddChild. Recede also accepts a valid orphan.
        if(seen.Count==1&&seen.First.TryGetTarget(out var first))
            Recede(first,.43f);
        Recede(icon,.09f/++seen.Count);
    }
    internal static void TemperSpark(Creature target,NHitSparkVfx spark)
    {
        if(PowerVisualSystem.Creatures.TryGetValue(target,out var actor)){
            actor.ImmediateRecoil(spark);
            return;
        }
        if(!StockSpark.TryGetValue(target,out var note))return;
        StockSpark.Remove(target);
        if(note.Frame!=Engine.GetProcessFrames()||!note.Print.TryGetTarget(out var print)||
           !ValidLayer(print)||!print.IsInGroup("hiro_pending_beats")||
           target.GetVfxContainer()!=print.GetParent()||
           NCombatRoom.Instance?.GetCreatureNode(target) is not { } focus)return;
        // Its factory returns an unattached scene. VfxSpawnPosition is
        // assigned in _Ready, so compare the final position at that signal.
        Vector2 expected=focus.VfxSpawnPosition;
        ulong layer=print.GetParent().GetInstanceId();
        float intensity=note.Index==0?.35f:.18f/(1+note.Index);
        void Match()=>Duet.Try("spark position",()=>{
            if(!ValidLayer(spark)||spark.GetParent()?.GetInstanceId()!=layer||
               spark.GlobalPosition.DistanceSquaredTo(expected)>1f)return;
            Recede(spark,intensity);
        });
        if(spark.IsNodeReady())Match();
        else spark.Connect(Node.SignalName.Ready,Callable.From(Match),(uint)GodotObject.ConnectFlags.OneShot);
    }
    // The game also spawns a bright orange spark on Hiro for every
    // reflected blow. Keep an isolated one intact. Only the second real
    // spark received by this hero on this exact instant-attack frame can
    // turn that stack into one glint. Never touch damage numbers.
    private WeakReference<NHitSparkVfx>? _backSpark;
    private ulong _backStamp;
    private int _backCount;
    private void ImmediateRecoil(NHitSparkVfx spark)
    {
        if(_burst==null||!IsLive||!PowerVisualSystem.Settings.AttackLight)return;
        ulong frame=Engine.GetProcessFrames();
        if((_following.LastOrDefault()??_burst).Frame!=frame)return;
        if(_backStamp!=frame||_backSpark==null){
            _backStamp=frame;_backCount=1;_backSpark=new(spark);
            return;
        }
        if(_backCount==1&&_backSpark.TryGetTarget(out var first)&&ValidLayer(first))
            Recede(first,.365f);
        Recede(spark,.18f/++_backCount);
    }
    // Perfected Strike installs two consecutive factories before our callback.
    // Touch only their exact, adjacent pair at this creature's spawn point.
    // An inserted factory, custom target or missing renderer keeps stock FX.
    internal static void TemperGreatSlash(Creature target)
    {
        if(target.GetVfxContainer() is not { } layer ||
           NCombatRoom.Instance?.GetCreatureNode(target) is not { } enemy)return;
        var end=layer.GetChildCount();
        if(end<2 || layer.GetChild(end-2) is not NBigSlashVfx edge ||
            layer.GetChild(end-1) is not NBigSlashImpactVfx contact)return;
        var at=enemy.VfxSpawnPosition;
        if(edge.GlobalPosition.DistanceSquaredTo(at)>1f||contact.GlobalPosition.DistanceSquaredTo(at)>1f)return;
        Recede(edge,.105f);
        Recede(contact,.085f);
    }
    // Cinder's own burst is inserted just before the card-specific impact.
    // The plume is anchored at the floor. Its large sparks cross the health
    // digits on short creatures, so move only that sprite's foot upward.
    internal static void TemperCinder(Creature target)
    {
        if(target.GetVfxContainer() is not { } layer||layer.GetChildCount()==0||
           layer.GetChild(layer.GetChildCount()-1) is not NFireBurstVfx fire||
           NCombatRoom.Instance?.GetCreatureNode(target) is not { } enemy)return;
        if(fire.GlobalPosition.DistanceSquaredTo(enemy.GetBottomOfHitbox())>1f)return;
        bool small=enemy.Hitbox.GetGlobalRect().Size.Y<308;
        Recede(fire,small?.24f:.46f);
        fire.GlobalPosition-=Vector2.Down*(small?32f:21f);
    }
    // Fiend Fire creates its fire column in BeforeDamage immediately after
    // our target callback, then sets its own scale and starts the real sound.
    // A one-use receipt on that exact cast prevents cross-player tinting.
    internal static void MarkPyre(Node2D fx,Creature target,int concurrent)
    {
        var node=NCombatRoom.Instance?.GetCreatureNode(target);
        if(node==null)return;
        fx.SetMeta("hiro_burn_owner",(long)node.GetInstanceId());
        fx.SetMeta("hiro_burn_frame",(long)Engine.GetProcessFrames());
        fx.SetMeta("hiro_burn_count",concurrent);
    }
    internal static void TemperPyre(Creature target,NGroundFireVfx fire)
    {
        if(!target.IsEnemy || target.GetVfxContainer() is not { } layer||layer.GetChildCount()==0||
           layer.GetChild(layer.GetChildCount()-1) is not Node2D hit||!hit.HasMeta("hiro_burn_frame")||
           hit.GetMeta("hiro_burn_frame").AsInt64()!=(long)Engine.GetProcessFrames()||
           NCombatRoom.Instance?.GetCreatureNode(target) is not { } enemy||
           hit.GetMeta("hiro_burn_owner").AsInt64()!=(long)enemy.GetInstanceId()||
           fire.GlobalPosition.DistanceSquaredTo(enemy.GetBottomOfHitbox())>1f)return;
        int duplicate=hit.GetMeta("hiro_burn_count",0).AsInt32();
        hit.RemoveMeta("hiro_burn_count");
        hit.RemoveMeta("hiro_burn_frame");
        hit.RemoveMeta("hiro_burn_owner");
        // A nine-card instant Fiend Fire puts nine floor plumes on
        // one pixel in one frame. Keep the initial ignition at full
        // authored opacity. Bound the sum of later underlays below
        // .05. The nine true contacts still light one after another.
        float rank=1+Math.Max(0,duplicate);
        Recede(fire,duplicate<=0?.225f:.072f/(rank*rank));
        fire.GlobalPosition-=Vector2.Down*21f;
    }
    internal void LocalSpellContrast<T>(Node2D? stock,float opacity) where T:CardModel
    {
        if(!IsLive||_openPlays.Count==0||!PowerVisualSystem.Settings.SkillLight||stock==null)return;
        var entry=_openPlays[^1];
        if(entry.Play.Card is not T||entry.Beat?.Phase!=(typeof(T)==typeof(Bloodletting)?"skill_blood":"skill_plain"))return;
        // Brand can pause for a hand choice after the seal has finished.
        // Remember a successful cast through that choice, never a timeout.
        if(ValidLayer(entry.Visual) || (entry.Play.Card is Brand && entry.Claimed && entry.Visual!=null))Recede(stock,opacity);
        else if(!entry.Claimed){
            entry.Early=stock;
            entry.Alpha=opacity;
        }
    }
    internal void MarkChallenge(CardPlay? play)
    {
        if(play!=null&&_openPlays.Count>0&&ReferenceEquals(_openPlays[^1].Play,play))
            _openPlays[^1].ChallengeDrawn=true;
    }
    internal bool HasSkillIcon(PowerModel power)
    {
        if(!IsLive||_openPlays.Count==0||!PowerVisualSystem.Settings.Allows(_openPlays[^1].Play.Card.Type))return false;
        var live=_openPlays[^1];
        // Only the two recipients of this actual Fight Me! grant. A
        // full-size icon would mask the attacks still in flight in Instant.
        if(live.ChallengeDrawn&&live.Play.Card is FightMe&&power is MegaCrit.Sts2.Core.Models.Powers.StrengthPower)
            return ReferenceEquals(power.Owner,_creature)||ReferenceEquals(power.Owner,live.Play.Target);
        if(!live.Claimed||!ValidLayer(live.Visual)||live.Visual!.HasMeta("hiro_fading"))return false;
        return live.Play.Card switch {
            Blaze => ReferenceEquals(live.Play.Target,power.Owner)&&ReferenceEquals(power.Applier,_creature)&&power is MegaCrit.Sts2.Core.Models.Powers.StrengthPower,
            OneTwoPunch or Rage or FlameBarrier => power.GetType().Name==live.Play.Card.GetType().Name+"Power",
            _=>false
        };
    }
    internal static void BlendStock(Creature target,string path)
    {
        if(path is not ("vfx/vfx_gaze" or "vfx/vfx_blood_wall" or "vfx/vfx_bloody_impact") ||
            !PowerVisualSystem.Creatures.TryGetValue(target,out var actor) ||
            NCombatRoom.Instance?.CombatVfxContainer is not { } room || room.GetChildCount()==0)return;
        if(room.GetChild(room.GetChildCount()-1) is not Node2D node ||
           node.SceneFilePath!="res://scenes/"+path+".tscn")return;
        var caster=NCombatRoom.Instance.GetCreatureNode(target);
        if(caster==null)return;
        var location=path=="vfx/vfx_blood_wall"?caster.GlobalPosition:caster.VfxSpawnPosition;
        if(node.GlobalPosition.DistanceSquaredTo(location)>1f)return;
        if(path=="vfx/vfx_gaze")actor.LocalSpellContrast<EvilEye>(node,.085f);
        else if(path=="vfx/vfx_bloody_impact"){
            actor.LocalSpellContrast<Bloodletting>(node,.12f);
            actor.LocalSpellContrast<Brand>(node,.25f);
            actor.LocalSpellContrast<DemonicShield>(node,.12f);
        }
        else actor.LocalSpellContrast<BloodWall>(node,.095f);
    }
}
// Native overlays are a cosmetic courtesy. If a future version changes a
// factory signature, keep that overlay and all of Hiro, including the rig.
internal static class NativeContrast
{
    internal static void Attach(Harmony harmony)
    {
        void TryPatch(Type host,string name,string post,params string[] types)
        {
            try
            {
                var target=AccessTools.GetDeclaredMethods(host).SingleOrDefault(method=>
                    method.IsStatic&&method.Name==name&&
                    method.GetParameters().Select(p=>p.ParameterType.Name).SequenceEqual(types));
                // The public overlay commands have no trailing beta option.
                if(target==null && host==typeof(VfxCmd) && types is ["Creature","String","Boolean"])
                    target=host.GetMethod(name,[typeof(Creature),typeof(string)]);
                if(target==null)throw new MissingMethodException(host.Name,name);
                harmony.Patch(target,postfix:new HarmonyMethod(typeof(NativeContrast),post));
            }
            catch(Exception error)
            {
                GD.PushWarning($"[HiroIronclad] Keeping native overlay {host.Name}.{name}: {error.Message}");
            }
        }
        TryPatch(typeof(VfxCmd),nameof(VfxCmd.PlayOnCreature),nameof(AfterWall),"Creature","String","Boolean");
        TryPatch(typeof(VfxCmd),nameof(VfxCmd.PlayOnCreatureCenter),nameof(AfterCenter),"Creature","String","Boolean");
        TryPatch(typeof(NHitSparkVfx),nameof(NHitSparkVfx.Create),nameof(AfterSpark),"Creature","Boolean");
        TryPatch(typeof(NFireBurningVfx),nameof(NFireBurningVfx.Create),nameof(AfterBarrier),"Creature","Single","Boolean");
        TryPatch(typeof(NGroundFireVfx),nameof(NGroundFireVfx.Create),nameof(AfterRitual),"Creature","VfxColor");
    }
    static void AfterSpark(Creature __0,NHitSparkVfx? __result)
    {
        if(__0!=null&&__result!=null)
            Duet.Try("instant spark",()=>PowerVisualContext.TemperSpark(__0,__result));
    }
    static void AfterWall(Creature __0,string __1)
    {
        if(__1=="vfx/vfx_blood_wall")Duet.Try("wall ink",()=>PowerVisualContext.BlendStock(__0,__1));
    }
    static void AfterCenter(Creature __0,string __1)
    {
        if(__1 is "vfx/vfx_gaze" or "vfx/vfx_bloody_impact")Duet.Try("self cast",()=>PowerVisualContext.BlendStock(__0,__1));
    }
    static void AfterBarrier(Creature __0,NFireBurningVfx? __result)
    {
        if(__0!=null&&__result!=null&&PowerVisualSystem.Creatures.TryGetValue(__0,out var actor))
            Duet.Try("ember veil",()=>actor.LocalSpellContrast<FlameBarrier>(__result,.14f));
    }
    static void AfterRitual(Creature __0,NGroundFireVfx? __result)
    {
        if(__0!=null&&__result!=null&&__0.IsEnemy)
            Duet.Try("pyre veil",()=>PowerVisualContext.TemperPyre(__0,__result));
        if(__0!=null&&__result!=null&&PowerVisualSystem.Creatures.TryGetValue(__0,out var actor))
            Duet.Try("ritual veil",()=>{
                actor.LocalSpellContrast<ForgottenRitual>(__result,.15f);
                actor.LocalSpellContrast<Brand>(__result,.145f);
            });
    }
}
