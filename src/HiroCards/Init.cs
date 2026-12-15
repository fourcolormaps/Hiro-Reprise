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
        new Harmony("HiroCards.Display").PatchAll(assembly);
        Callable.From(Catalog.FindConflicts).CallDeferred();
        GD.Print("[HiroCards] registered");
    }
}
