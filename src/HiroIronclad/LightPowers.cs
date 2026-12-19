using Godot;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Powers;
namespace HiroIronclad;

internal static partial class SignatureEffects
{
    internal static Node2D? Keep(PowerVisualContext actor)
    {
        if(_script==null||!actor.IsLive||!PowerMoves.Effects||!Duet.Settings.Wards)return null;
        if(_script.New().AsGodotObject() is not Node2D fx)return null;
        try
        {
            fx.Name="HiroVows"+fx.GetInstanceId();
            fx.SetMeta("hiro_signature_effect",true);
            fx.AddToGroup("hiro_active_vows");
            Stamp(fx,"keep");
            fx.Call("configure",actor.Sprite,"keep","keep",0,Skin(actor),1f,false,Vector2.Zero,Vector2.Zero,0f,false);
            fx.Set("reprise_grade",Duet.Settings.EffectTier);
            fx.Call("lumen_configure","","keep",true,false,default(Rect2),0,false,0f);
            fx.ZIndex=actor.Sprite.ZIndex;
            var parent=actor.Sprite.GetParent();
            parent.AddChild(fx);
            parent.MoveChild(fx,actor.Sprite.GetIndex());
            return fx;
        }
        catch{fx.QueueFree();throw;}
    }
}

internal sealed partial class PowerVisualContext
{
    // One rear canvas for all eight motifs. It reads only confirmed powers,
    // so two copies of a card brighten one emblem, never stack two canvases.
    private Node2D? _keptLight;
    private static int Motif(PowerModel p)=>p switch {
        CrimsonMantlePower=>1,InfernoPower=>2,DarkEmbracePower=>4,FeelNoPainPower=>8,
        PyrePower=>16,CorruptionPower=>32,JugglingPower=>64,RupturePower=>128,_=>0
    };
    private void RetireMotifs()
    {
        if(ValidLayer(_keptLight)){_keptLight!.Hide();_keptLight.QueueFree();}
        _keptLight=null;
    }
    private void RefreshMotifs(PowerModel? removed=null)
    {
        if(!IsLive||_won||!PowerMoves.Effects||!Plan.Wards||!_arrived||!_opened||_fallenForm.HasValue)
        {RetireMotifs();return;}
        int mask=0,intense=0;
        bool rampart=false;
        foreach(var p in _creature.Powers){
            if(ReferenceEquals(removed,p)||p.Amount<=0)continue;
            int bit=Motif(p);
            mask|=bit;
            if(p.Amount>1)intense|=bit;
            if(p is BarricadePower)rampart=true;
        }
        if(mask==0){RetireMotifs();return;}
        if(!ValidLayer(_keptLight))_keptLight=SignatureEffects.Keep(this);
        if(!ValidLayer(_keptLight))return;
        var fx=_keptLight!;
        fx.SetMeta("hiro_mask",mask);
        fx.Call("keep_sync",mask,intense,SignatureEffects.Skin(this),rampart,Duet.Settings.EffectTier);
    }
    private void MotifChanged(PowerModel p,bool removed=false)
    {
        if(!Plan.Wards||Motif(p)==0&&p is not BarricadePower)return;
        Duet.Try("persistent card lights",()=>RefreshMotifs(removed?p:null));
    }
    private void GiveSpace(string role)
    {
        if(!ValidLayer(_keptLight))return;
        float seconds=role switch{"edge" or "spent"=>.38f,"spell"=>.48f,"power"=>.71f,"gather"=>.24f,_=>0f};
        if(seconds>0f)_keptLight!.Call("keep_quiet",seconds/Math.Min(SignatureMoves.Rate,2f));
    }
}
