using System.Collections;
using System.Reflection;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Modding;

namespace HiroCards;

// Optional Skin Changer integration. Bind by signature so standalone HiroCards
// and games without the selector keep the original renderer.
internal static class SkinFollow
{
    private const string Group = "ironclad", Hero = "HiroIronclad", Pack = "HiroCards", Original = "__base__";
    private static readonly StringComparer Id = StringComparer.OrdinalIgnoreCase;
    private static Func<string, string>? selected;
    private static Func<CardModel, string>? effective;
    private static Func<string, string, bool>? selectCards;
    private static MethodInfo? characters, priorities;
    private static bool ready, syncing, warned;
    private static bool bound, selectorOwnsCards;
    internal static bool Linked => ready;
    internal static bool HiroSelected {get;private set;}

    internal static bool ManagerBlocksRole()
    {
        try{
            var registry=AppDomain.CurrentDomain.GetAssemblies()
                .Select(a=>a.GetType("Sts2SkinManager.Runtime.ManagedDllRegistry")).FirstOrDefault(t=>t!=null);
            return registry?.GetMethod("ShouldBlock",BindingFlags.Public|BindingFlags.Static,
                null,[typeof(string)],null)?.Invoke(null,[Hero]) is true;
        }catch(Exception ex){Warn(ex);return false;}
    }

    internal static void StyleChanged()
    {
        // A different skin owns its own card set, even if the player is
        // editing Hiro's preference in the background.
        if(!ready)return;
        try{if(Id.Equals(selected!(Group),Hero))Sync();}
        catch(Exception e){Warn(e);}
    }
    internal static void AfterMods(Harmony harmony)
    {
        Catalog.FindConflicts();
        if(!bound)Install(harmony);
        if(bound){
            AvoidFalseDetection(harmony);
            if(!ready)Sync();
        }
    }

    internal static void Install(Harmony harmony)
    {
        if(bound)return;
        var service = AppDomain.CurrentDomain.GetAssemblies()
            .Select(a => a.GetType("STS2SkinChanger.Core.SkinService")).FirstOrDefault(t => t != null);
        if (service == null) return;
        try
        {
            MethodInfo Method(string name, params Type[] args) =>
                service.GetMethod(name, BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static,
                    null, args, null) ?? throw new MissingMethodException(name);
            selected = Method("GetGlobalDisplayedSelection", typeof(string)).CreateDelegate<Func<string, string>>();
            effective = Method("GetEffectiveCardSelection", typeof(CardModel)).CreateDelegate<Func<CardModel, string>>();
            selectCards = Method("ApplyCardSelection", typeof(string), typeof(string))
                .CreateDelegate<Func<string, string, bool>>();
            characters = Method("GetRawCharacterSkinOptions", typeof(string));
            priorities = Method("GetCardPriorityOptions", typeof(string));
            var initialize = Method("InitializeCardGroupsAfterModels");
            var select = Method("ApplySelection", typeof(string), typeof(string));
            bound=true;
            harmony.Patch(select, postfix: new HarmonyMethod(typeof(SkinFollow), nameof(AfterChoice)));
            harmony.Patch(initialize, postfix: new HarmonyMethod(typeof(SkinFollow), nameof(AfterCatalog)));
        }
        catch (Exception error) { Warn(error); }
    }

    // Sync on successful character changes only. Do not overwrite later card
    // edits on each redraw, nor let a multiplayer preview change local settings.
    private static void AfterCatalog()
    {
        if (!ready) Sync();
    }

    private static void AfterChoice(string __0, bool __result)
    {
        if (__result && Id.Equals(__0, Group)) Sync();
    }

    private static object[] Options(MethodInfo method) =>
        ((IEnumerable)method.Invoke(null, [Group])!).Cast<object>().ToArray();

    private static T Read<T>(object row, string property) =>
        (T)(row.GetType().GetProperty(property)?.GetValue(row) ?? throw new MissingMemberException(property));

    private static void Sync()
    {
        if (syncing) return;
        syncing = true;
        try
        {
            if (!Catalog.CanFollow) return;
            var cards = Options(priorities!);
            if (cards.Length == 0) return;
            // A cards-only installation can still be selected per card. It
            // has no role to follow and must never override the selector.
            selectorOwnsCards = cards.Any(c => Id.Equals(Read<string>(c, "OptionId"), Pack));
            if (!selectorOwnsCards || !Options(characters!).Any(c => Id.Equals(Read<string>(c, "Id"), Hero))) return;

            var skin = selected!(Group);
            // Hiro ships its art separately. Other integrated skins use their
            // provider ID for both categories. Unknown skins use native art.
            HiroSelected=Id.Equals(skin,Hero);
            var wanted = HiroSelected ? (Catalog.Style=="Vanilla"?Original:Pack) : skin;
            var target = cards.Select(c => Read<string>(c, "OptionId"))
                .FirstOrDefault(option => Id.Equals(option, wanted)) ?? Original;
            // Apply only the category. Skin Changer keeps individual choices,
            // invalidates its portrait cache and remounts the correct overlay.
            ready = true;
            if (cards.Any(c => Read<bool>(c, "Enabled") != Id.Equals(Read<string>(c, "OptionId"), target)) &&
                !selectCards!(Group, target))
                throw new InvalidOperationException("Skin Changer rejected " + target);
            GD.Print($"[HiroCards] Follow {skin} -> {target}");
        }
        catch (Exception error) { Warn(error); }
        finally { syncing = false; }
    }

    // These two tested builds trigger a restart: the manager otherwise
    // mistakes the selector's Defect hooks for an installed character skin.
    // Leave its persisted assignments, prompts for other mods, and scanning
    // of actual skin providers alone. Apply only to this one scan.
    private const string SelectorId = "Gurio.SkinChanger";
    private static void AvoidFalseDetection(Harmony harmony)
    {
        try{
            var mods=ModManager.GetLoadedMods().Select(m=>m.manifest).ToArray();
            if(!mods.Any(m=>m?.id=="Sts2SkinManager" && m.version=="0.28.0")||
               !mods.Any(m=>m?.id==SelectorId && m.version=="1.0.46"))return;
            var scanner=AppDomain.CurrentDomain.GetAssemblies()
                .Select(a=>a.GetType("Sts2SkinManager.Runtime.DllSkinDetectionService")).FirstOrDefault(t=>t!=null);
            var run=scanner?.GetMethod("Run",BindingFlags.Static|BindingFlags.NonPublic,null,
                [typeof(IReadOnlyList<string>),typeof(string),typeof(string),typeof(IReadOnlySet<string>),
                 typeof(HashSet<string>),typeof(HashSet<string>)],null);
            if(run?.GetParameters()[4].Name!="alreadyDetected")return;
            harmony.Patch(run,prefix:new HarmonyMethod(typeof(SkinFollow),nameof(RecognizeSelector)));
        }catch(Exception e){GD.PushWarning("[HiroCards] Optional skin manager integration: "+e.GetBaseException().Message);}
    }

    private static void RecognizeSelector(ref HashSet<string> alreadyDetected)
    {
        if(alreadyDetected==null||alreadyDetected.Contains(SelectorId))return;
        alreadyDetected=new HashSet<string>(alreadyDetected,alreadyDetected.Comparer){SelectorId};
        GD.Print("[HiroCards] Skin Manager: identified Skin Changer as a selector for this scan.");
    }

    internal static bool OriginalSelected(CardModel card)
    {
        if(!ready||!HiroSelected)return false;
        try{return Id.Equals(effective!(card),Original);}
        catch(Exception error){Warn(error);return false;}
    }

    internal static bool UseFrame(CardModel card)
    {
        if (!ready && !selectorOwnsCards) return true;
        try { return Id.Equals(effective!(card), Pack); }
        catch (Exception error) { Warn(error); return false; }
    }

    private static void Warn(Exception error)
    {
        if (warned) return;
        warned = true;
        GD.PushWarning("[HiroCards] Skin follow unavailable: " + error.GetBaseException().Message);
    }
}
