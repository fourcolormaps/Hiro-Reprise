using Godot;
using MegaCrit.Sts2.Core.Bindings.MegaSpine;

namespace HiroIronclad;

// Everything in this file belongs to the preview's Stage. We don't look up
// creatures, use card models, or even require a run for the demonstration.
internal static partial class Edition
{
    private static void Instruments(Control page,Control stage,string key,float speed){
        var picture=key switch{
            "energy"=>dial??=Texture("dial"),"health"=>shield??=Texture("aegis"),_=>seal??=Texture("seal")
        }??throw new InvalidDataException(key);
        var host=page.Call("display_case",stage,key,picture).As<Control>();
        string kind=key switch{"energy"=>"dial","map"=>"ink","health"=>"vines",_=>"seal"};
        var graph=Mount(host,kind,picture)??throw new InvalidDataException(kind);
        if(key=="map"){
            var stamp=Mount(host.GetNode<Control>("Here"),"stamp",picture)??throw new InvalidDataException("stamp");
            host.MoveChild(graph,0);
            stamp.Set("tempo",speed);
        }
        page.Call("try_case",host,key,graph);
    }
}
internal static partial class SignatureEffects
{
    internal static void Rehearse(Control stage,Node2D row,Node2D actor,string key,float speed)
    {
        var attack=_script??throw new InvalidOperationException("signature visual unavailable");
        var player=new MegaSprite(actor).GetAnimationState();
        actor.Call("set_time_scale",speed);
        player.SetAnimation("idle_loop",true);
        Node2D Prop(string kind,bool back=false,int n=1){
            var fx=Duet.NewLayer("Sample"+kind)!;
            row.AddChild(fx);
            if(back)row.MoveChild(fx,actor.GetIndex());
            fx.Call("configure",actor,kind,speed,n,false,true,0);
            fx.Call("intensity",Edition.Opt.EffectTier);
            fx.Set("tempo",speed);
            return fx;
        }
        void Take(string phase,bool end=true){
            player.SetAnimation("hiro_"+phase,false);
            if(end)player.AddAnimation("idle_loop");
        }
        var sequence=stage.CreateTween();
        sequence.SetSpeedScale(speed);
        void Cue(double dt,Action action){
            if(dt>0)sequence.TweenInterval(dt);
            sequence.TweenCallback(Callable.From(()=>{
                if(GodotObject.IsInstanceValid(actor)&&actor.IsInsideTree()&&!actor.IsQueuedForDeletion())
                    Duet.Try("rehearsal",action);
            }));
        }
        if(key=="bastion"){
            var power=_powerScript??throw new InvalidOperationException("power visual unavailable");
            Cue(.12,()=>{
                Take("power_bastion");
                foreach(string part in new[]{"back","cast"}){
                    var f=(Node2D)power.New().AsGodotObject()!;
                    f.Call("configure_power",actor,"power_bastion",part,"default",speed,.25f,.98f,false,default(Variant),0);
                    row.AddChild(f);
                    if(part=="back")row.MoveChild(f,actor.GetIndex());
                }
            });
            Cue(.29,()=>Prop("rp_bastion",true).Call("fortify",12));
            Cue(.96,()=>row.GetNode<Node2D>("Samplerp_bastion").Call("fortify",42));
            return;
        }
        var target=new Control{Name="Mark",Position=new Vector2(704,183),Size=new Vector2(210,306),MouseFilter=Control.MouseFilterEnum.Ignore};
        stage.AddChild(target);
        var marker=Edition.Mount(target,"practice")!;
        marker.Set("tempo",speed);
        if(key=="taunt"){
            Cue(.15,()=>{
                Take("skill_taunt");
                var f=(Node2D)attack.New().AsGodotObject()!;
                f.Call("configure_skill",actor,"skill_taunt","default",speed,.25f,.83f,false,target,0);
                f.Set("reprise_grade",Edition.Opt.EffectTier);
                row.AddChild(f);
            });
            Cue(.31,()=>marker.Call("press","OnPress"));
            return;
        }
        var fuel=key=="fiend"?Prop("rp_fuel",false,4):null;
        if(fuel!=null)for(int i=0;i<4;i++)Cue(.075,()=>fuel.Call("one_fuel"));
        int count=fuel==null?1:4;
        for(int i=0;i<count;i++){
            int k=i;
            string phase=i%2==0?key:"fiend_return";
            void Flash(bool impact){
                var f=(Node2D)attack.New().AsGodotObject()!;
                var hit=target.GetGlobalRect();
                f.Call("configure",actor,key,phase,k,"default",speed,impact,hit.GetCenter(),
                    new Vector2(hit.GetCenter().X,hit.End.Y),hit.Size.X,Edition.Opt.EnableAfterimages);
                f.Set("reprise_grade",Edition.Opt.EffectTier);
                f.Set("block_charge",40);
                row.AddChild(f);
            }
            Cue(i==0?(fuel==null?.18:.31):.215,()=>{
                Take(phase,k==count-1);
                fuel?.Call("one_flame",k);
                Flash(false);
            });
            Cue(.164,()=>{
                marker.Call("press","OnPress");
                Flash(true);
            });
        }
        Cue(.12,()=>fuel?.Call("release_fuel"));
    }
}
