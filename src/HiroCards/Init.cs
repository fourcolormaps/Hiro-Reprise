using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Modding;
namespace HiroCards;
[ModInitializer(nameof(Initialize))]
public static class Init
{
    public static void Initialize()
    {
        var assembly=typeof(Init).Assembly;
        var harmony=new Harmony("HiroCards.Display");
        harmony.PatchAll(assembly);
        OnInspect.Install(harmony);
        SkinFollow.Install(harmony);
        Callable.From(()=>SkinFollow.AfterMods(harmony)).CallDeferred();
        GD.Print($"[HiroCards] registered, native portraits={PortraitLayout.Count}, default={Catalog.Style}");
    }
}
