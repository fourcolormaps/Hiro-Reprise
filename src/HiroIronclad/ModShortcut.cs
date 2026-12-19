using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Nodes.Screens.ModdingScreen;

namespace HiroIronclad;
internal static class ModShortcut
{
    internal static void Attach(Harmony api){
        var type=typeof(NModInfoContainer);
        var fill=AccessTools.Method(type,"Fill",[typeof(Mod)]);
        var clear=AccessTools.Method(type,"Clear",Type.EmptyTypes);
        if(fill==null||clear==null)return;
        api.Patch(clear,postfix:new HarmonyMethod(typeof(ModShortcut),nameof(Cleared)));
        api.Patch(fill,postfix:new HarmonyMethod(typeof(ModShortcut),nameof(Filled)));
    }
    static void Cleared(NModInfoContainer __instance)=>Duet.Try("mod panel",()=>Edition.SyncModEntry(__instance,false));
    static void Filled(NModInfoContainer __instance,Mod __0)=>Duet.Try("mod panel",()=>
        Edition.SyncModEntry(__instance,__0?.manifest?.id=="HiroIronclad"));
}
