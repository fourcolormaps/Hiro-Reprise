using System.Reflection;
using System.Runtime.CompilerServices;

namespace HiroIronclad;

// Move the first JIT pass on the local hot methods to mod initialization.
// No reflection on the game, no patching, no invocation or gameplay events.
// Only the enabled families are prepared. An unsupported runtime stays lazy.
internal static class FirstCast
{
    [Flags] enum Family { Shared=1, Attack=2, Skill=4, Power=8, Portrait=16 }
    private static Family prepared;
    private static bool failed;

    internal static void Prepare(PowerVisualSettings settings)
    {
        if(failed||!settings.HasCards||!RuntimeFeature.IsDynamicCodeCompiled)return;
        Family enabled=Family.Shared;
        if(settings.AttackLight)enabled|=Family.Attack;
        if(settings.SkillLight)enabled|=Family.Skill;
        if(settings.PowerLight)enabled|=Family.Power;
        if(settings.AnyCut)enabled|=Family.Portrait;
        var need=enabled&~prepared;
        if(need==0)return;
        try{
            if((need&Family.Shared)!=0){
                Methods(typeof(PowerVisualContext),"N1SelectCard","N1Released","BeginSkillOrPower","NoteCardStart",
                    "N1Choose","Prepare","GiveSpace","PlayFinished","LiftAfterRecovery","FinishInNewForm");
                Methods(typeof(SignatureEffects),"Measure","ObserveCost","EndCost");
                Methods(typeof(CardCastVisualPatch),"Postfix");
                Methods(typeof(PowerVisualSettings),"AllowsInk");
                Methods(typeof(ConfirmLight),"Postfix");
            }
            if((need&Family.Attack)!=0){
                Methods(typeof(SignatureMoves),"Resolve","Phase");
                Methods(typeof(PowerVisualContext),"FrameLight","EaseShortWindup","SignatureStarted",
                    "AlignImpact","N1Contact","TemperSpark","Footprint");
                Methods(typeof(SignatureCast),"StartBeat","OnTarget");
                Methods(typeof(SignatureEffects),"Illuminate","LitAttack");
                Methods(typeof(SignatureCommand),"Prefix");
                Methods(typeof(LightBook),"Treatment");
            }
            if((need&Family.Skill)!=0){
                Methods(typeof(SkillMoves),"Chosen");
                Methods(typeof(SignatureEffects),"Skill","LitCast");
                Methods(typeof(PowerVisualContext),"PowerBlock","ReceivedBlock","StartCastEffects","TakeCast","CanStart");
            }
            if((need&Family.Power)!=0){
                Methods(typeof(SignatureEffects),"Power","PowerLayer");
                Methods(typeof(PowerVisualContext),"Applied","HasSkillIcon","HasReplacement");
            }
            if((need&Family.Portrait)!=0)Methods(typeof(SignatureEffects),"Cut");
            prepared|=enabled;
        }catch(Exception e){
            failed=true;
            Godot.GD.Print("[HiroIronclad] First use compilation left to runtime. "+e.GetType().Name);
        }
    }

    private static void Methods(Type t,params string[] names)
    {
        const BindingFlags flags=BindingFlags.Public|BindingFlags.NonPublic|BindingFlags.Static|
            BindingFlags.Instance|BindingFlags.DeclaredOnly;
        foreach(var name in names){
            var method=t.GetMethod(name,flags);
            if(method!=null&&!method.ContainsGenericParameters)RuntimeHelpers.PrepareMethod(method.MethodHandle);
        }
    }
}
