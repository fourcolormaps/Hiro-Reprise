// Copyright (c) 四色地图和GPT-6.3 Astra
// SPDX-License-Identifier: MIT
using System.Reflection;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Nodes.Events;
using MegaCrit.Sts2.Core.Nodes.Relics;
using MegaCrit.Sts2.Core.Nodes.Vfx;

namespace HiroIronclad;

internal static class RelicThumbnails
{
    // Only the four verified small-icon consumers. The character selectors,
    // reward, detail and lock screens keep their existing behavior.
    // Run once after BloomIcon and BloomOutline are installed. A consumer compiled
    // before then can contain an inlined copy of the original tiny model getter.
    internal static void Attach()
    {
        var patches = new Harmony("local.hiro.ironclad.visuals");
        var refresh = new HarmonyMethod(typeof(RelicThumbnails), nameof(Recompile));
        Refresh(typeof(NRelic), "Reload");
        Refresh(typeof(NRelicInventoryHolder), "DoFlash");
        Refresh(typeof(NRelicFlashVfx), "StartVfx", asyncBody: true);
        Refresh(typeof(NEventOptionButton), nameof(NEventOptionButton._Ready));

        void Refresh(Type type, string name, bool asyncBody = false)
        {
            try
            {
                MethodInfo? target = AccessTools.DeclaredMethod(type, name, Type.EmptyTypes);
                if (asyncBody && target != null) target = AccessTools.AsyncMoveNext(target);
                if (target == null) throw new MissingMethodException(type.Name, name);
                if (Harmony.GetPatchInfo(target)?.Transpilers.Any(p => p.PatchMethod == refresh.method) == true) return;
                patches.Patch(target, transpiler: refresh);
            }
            catch (Exception e)
            {
                GD.PushWarning($"[HiroIronclad] Relic thumbnail refresh skipped at {type.Name}.{name}: {e.GetBaseException().Message}");
            }
        }
    }

    // Deliberately re-emit the existing IL. Harmony rebuilds each caller from IL
    // with the getter patches in place, discarding any old native inline copy.
    // No per-draw callback, second texture lookup, direct UI writes or changes
    // to another skin's getter chain, the locked state, materials or animation.
    private static IEnumerable<CodeInstruction> Recompile(IEnumerable<CodeInstruction> instructions)
        => instructions;
}
