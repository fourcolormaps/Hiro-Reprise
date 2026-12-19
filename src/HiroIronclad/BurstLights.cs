using Godot;
using MegaCrit.Sts2.Core.Models;
using System.Runtime.CompilerServices;

namespace HiroIronclad;

// An instant AttackCommand can land every hit before a single screen refresh.
// The native builder still supplies each live target. Keep those short-lived
// drawings dormant in their native VFX parent, grouped by attack ordinal. Only
// the Spine crossing may make them visible. These values contain no command,
// player or creature and never write to the combat model.
internal sealed partial class AsterBurst
{
    internal sealed record Print(Node2D Ink,string Id,string Form,ulong Victim,Rect2 Bounds,int Amount,int Beat);
    private readonly Dictionary<int,List<Print>> _strikes=[];
    // Replays can start another AttackCommand on the very same frame.
    // A per-instance token associates them, without retaining the card.
    internal readonly ulong Frame;
    internal readonly object Token;
    internal int Count;
    internal readonly HiroVisualState Form;
    internal AsterBurst(object token,ulong frame,HiroVisualState form){Token=token;Frame=frame;Form=form;}
    internal int Remaining=>Math.Max(0,Count-_next);
    private int _next;
    private bool _closed;
    internal bool WaitForBlade(Print mark)
    {
        if(_closed||mark.Beat<_next)return false;
        if(!_strikes.TryGetValue(mark.Beat,out var row))_strikes[mark.Beat]=row=[];
        mark.Ink.Hide();
        mark.Ink.ProcessMode=Node.ProcessModeEnum.Disabled;
        mark.Ink.AddToGroup("hiro_pending_beats");
        row.Add(mark);
        return true;
    }
    private static bool Valid(Node2D node)=>GodotObject.IsInstanceValid(node)&&!node.IsQueuedForDeletion();
    internal void Cross(PowerVisualContext actor)
    {
        if(_closed||!_strikes.Remove(_next++,out var row))return;
        foreach(var v in row){
            var fx=v.Ink;
            if(!Valid(fx))continue;
            try{
                if(!actor.IsLive||!PowerVisualSystem.Settings.AttackLight||!fx.IsInsideTree()){
                    fx.QueueFree();continue;
                }
                fx.RemoveFromGroup("hiro_pending_beats");
                actor.FrameLight(fx,v.Id,v.Form,"hit",null,v.Bounds,v.Amount,v.Beat,v.Victim);
                fx.ProcessMode=Node.ProcessModeEnum.Inherit;
                fx.Show();
                fx.QueueRedraw();
            }catch(Exception e){
                if(Valid(fx))fx.QueueFree();
                SignatureEffects.Warn(e);
            }
        }
    }
    internal void Clear()
    {
        _closed=true;
        Tail.Clear();
        foreach(var layer in _layers)if(Valid(layer.Ink))layer.Ink.QueueFree();
        _layers.Clear();
        foreach(var row in _strikes.Values)
            foreach(var mark in row)
                if(Valid(mark.Ink))mark.Ink.QueueFree();
        _strikes.Clear();
    }
}

internal sealed partial class PowerVisualContext
{
    private readonly ConditionalWeakTable<CardModel,object> _strokes=new();
    internal AsterBurst StartSeries(CardModel source,ulong frame)
    {
        var token=_strokes.GetValue(source,static _=>new object());
        var active=_following.LastOrDefault()??_burst;
        if(active!=null&&active.Frame==frame&&active.Form==VariantMode&&ReferenceEquals(active.Token,token))return active;
        return new(token,frame,VariantMode);
    }
    private void ChangeBurst(AsterBurst? next=null)
    {
        if(ReferenceEquals(next,_burst))return;
        var before=_burst;
        _burst=next;
        before?.Clear();
        while(_following.TryDequeue(out var later))later.Clear();
    }
    // Each entry has its own artwork, local ordinals and immutable target
    // positions. A confirmed Demon Form can bridge to its new set of gestures.
    // A hit reaction, fallen actor or different combat cancels this score.
    private readonly Queue<AsterBurst> _following=new();
    private float _carryBlade;
    private int _clipContacts;
    private int Outstanding=> (_burst?.Remaining??0)+_following.Sum(q=>q.Remaining);
    private bool BladeBusy=>_burst is { } front&&(front.Remaining>0||_following.Count>0);
    private float BladeTempo
    {
        get {
            if(_rate<=2||_burst==null)return _rate;
            if(_curtain.HasValue)return LastTempo;
            // A long X play, or several different cards arriving together,
            // can outrun a real-time recovery. Use only the surplus frames
            // between contacts. Keep the final stroke at the usual speed.
            int debt=Outstanding-(_following.Count>0?1:4);
            if(debt<=0)return _rate;
            float tick=(float)Sprite.GetProcessDeltaTime()*60f;
            float ceiling=tick>1f?Math.Clamp(5.5f/tick,_rate,4.6f):4.6f;
            return Math.Min(ceiling,_rate+.33f*debt);
        }
    }
    // Rewards may obscure an instant kill within a few frames. The
    // reward animation belongs to the game. Shorten just the outstanding
    // preparation, leaving each real contact and its follow-through.
    private float LastTempo=>Math.Clamp(5.36f/Math.Max(.01f,(float)Sprite.GetProcessDeltaTime()*60f),2.5f,5.36f);
    private static float LastApproach(string? key)=>(key!=null&&AsterCuts.Casts.TryGetValue(key,out var cast)?cast.Hit:Contact(key))-7.6f;
    private void ClosingTempo()
    {
        if(_rate<=2||_clipContacts>0||!BladeBusy)return;
        using var track=_state.GetCurrent(0);
        if(track==null)return;
        string? current=Current();
        float start=_burst?.IsCrown==true?CurrentFrames():Math.Max(CurrentFrames(),LastApproach(current));
        track.BoundObject.Call("set_track_time",start/60f);
        track.BoundObject.Call("set_mix_duration",.023f);
        track.SetTimeScale(LastTempo);
    }
    private static bool Twin(string? clip)=>AsterNames.Canonical(clip)=="hiro_n1_instant_pair";
    // Consume the next visual only after a real Spine contact. A queued
    // gesture may start on the current native trigger or on n1_lowered.
    private string? StepBlade()
    {
        if(_burst==null)return null;
        if(_burst.Tail.TryDequeue(out var next)){
            _releaseOffset=0;
            return _burst.Expected=next;
        }
        if(!_following.TryDequeue(out var pending))return null;
        _burst.Clear();
        _burst=pending;
        _releaseOffset=pending.Lift??0;
        return pending.Expected;
    }
    private string ContinueBlade(AsterBurst incoming,string name)
    {
        incoming.Expected=name;
        if(_burst is not { } active||ReferenceEquals(active,incoming)||!BladeBusy||
           Current()!=active.Expected||(_transforming&&!active.IsCrown)||_won||
           // Fight Me! grants strength before its replay. Keep the first
           // two contacts in the granting form and the replay in the new one.
           !CanFollow(active.Form,incoming.Form)){
            ChangeBurst(incoming);
            return name;
        }
        if(_following.Count==0||!ReferenceEquals(_following.Last(),incoming))
            _following.Enqueue(incoming);
        return ResumeBlade(active)??name;
    }
    private string? ResumeBlade(AsterBurst active)
    {
        _carryBlade=0;
        // A different attack can take the track before the first frame
        // even renders. Preserve the motion already travelled by the blade.
        // We never fast-forward across an authored contact to catch up.
        _waitingForRecovery=false;
        if(_clipContacts==0){
            _carryBlade=CurrentFrames();
            _releaseOffset=0;
            return active.Expected!;
        }
        // Twin's compact clip has two crossings. After the first, link
        // into the authored upstroke, without re-emitting the first event.
        if(Twin(active.Expected)&&_clipContacts==1&&active.Remaining>0)
            return active.Expected=SignatureMoves.Clip("pair_return",active.Form);
        return StepBlade();
    }
}
