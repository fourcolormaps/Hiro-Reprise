using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes.Cards;

namespace HiroCards;
[HarmonyPatch(typeof(NCard),"Reload")]
internal static class OnReload
{
    // Skin Changer snapshots the native layout on Reload, including upgrade
    // previews. Remove our previous face before that snapshot is taken.
    [HarmonyPriority(Priority.First + 1)]
    static void Prefix(NCard __instance)
    {
        Catalog.Forget(__instance);
    }

    [HarmonyAfter("Gurio.SkinChanger")]
    [HarmonyPriority(Priority.Last)]
    static void Postfix(NCard __instance)=>Catalog.Refresh(__instance);
}
[HarmonyPatch(typeof(NCard),nameof(NCard.UpdateVisuals))]
internal static class OnUpdate
{
    [HarmonyAfter("Gurio.SkinChanger")]
    [HarmonyPriority(Priority.Last)]
    static void Postfix(NCard __instance)=>Catalog.Refresh(__instance);
}
internal static class OnInspect
{
    internal static bool HasSetter {get;private set;}
    internal static void Install(Harmony harmony)
    {
        // v0.111 ends inspect with UpdateVisuals. Only v0.115 replaces
        // the portrait once more afterwards.
        var set=typeof(NCard).GetMethod("SetPortraitTexture",[typeof(Texture2D)]);
        HasSetter=set!=null;
        if(set!=null)harmony.Patch(set,postfix:new HarmonyMethod(typeof(OnInspect),nameof(Postfix)));
    }
    static void Postfix(NCard __instance)=>Catalog.Refresh(__instance,true);
}
[HarmonyPatch(typeof(NCard),nameof(NCard.OnFreedToPool))]
internal static class BeforeRecycle
{
    static void Prefix(NCard __instance)=>Catalog.Recycle(__instance);
}
[HarmonyPatch(typeof(NCard),nameof(NCard.OnReturnedFromPool))]
internal static class BeforeReuse
{
    static void Prefix(NCard __instance)=>Catalog.Recycle(__instance);
}

internal static class Gilt
{
    internal static readonly Shader Shader=new(){ Code="""
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D painting:source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 edge;
uniform float drop;
uniform float fit;
uniform float shine;
uniform float fade;
varying vec4 tint;
void vertex(){
    tint=COLOR;
}
void fragment(){
    vec2 base=vec2(edge.x,edge.y);
    vec2 size=vec2(1.-2.*edge.x,1.-edge.y-edge.z);
    vec2 coord=(UV-base)/size;
    vec2 metric=vec2(1.,1.40666667);
    vec2 dist=abs((UV-base-size*.5)*metric)-size*metric*.5+edge.w;
    float sdf=length(max(dist,vec2(0.))) + min(max(dist.x,dist.y),0.)-edge.w;
    float aa=max(fwidth(sdf),.0001);
    float mask=1.-smoothstep(-.5*aa,.5*aa,sdf);
    vec2 paper=coord;
    float ratio=(size.x/(1.40666667*size.y))/max(fit,.1);
    if(ratio>1.){
        paper.y=coord.y/ratio;
    }else{
        paper.x=(coord.x-.5)*ratio+.5;
    }
    paper.y-=drop;
    vec3 ink=texture(painting,paper).rgb;
    ink*=mix(.38,1.,smoothstep(-.01,.035,paper.y));
    ink*=.72+.28*smoothstep(.0,.065,-sdf);
    ink=mix(ink,vec3(.016,.006,.018),smoothstep(fade,.778,UV.y)*.84);
    vec4 frame=texture(TEXTURE,UV);
    if(shine>.5){
        float sweep=fract(TIME*.185)*2.7-.75;
        float light=smoothstep(.0,1.,max(0.,1.-abs(sweep-(UV.x*.74+UV.y*.35))/.13));
        frame.rgb+=vec3(.22,.16,.06)*light*frame.a;
    }
    float a=frame.a+mask*(1.-frame.a);
    vec3 col=(ink*mask*(1.-frame.a)+frame.rgb*frame.a)/max(a,.0001);
    COLOR=vec4(col,a)*tint;
}
""" };
}

[HarmonyPatch(typeof(MegaCrit.Sts2.Core.Nodes.Screens.NInspectCardScreen),"UpdateCardDisplay")]
internal static class OnInspectComplete
{
    [HarmonyAfter("Gurio.SkinChanger")]
    [HarmonyPriority(Priority.Last)]
    static void Postfix(MegaCrit.Sts2.Core.Nodes.Screens.NInspectCardScreen __instance)
    {
        var card=__instance.GetNodeOrNull<NCard>("Card");
        // Public has no second portrait write. Upgrade the hand texture
        // to the detailed painting here, once the preview has its model.
        if(!OnInspect.HasSetter&&card!=null)Catalog.Refresh(card,true);
        if(SkinFollow.Linked&&SkinFollow.HiroSelected&&Catalog.Style!="Classic")
            Catalog.FinishInspect(card);
    }
}
