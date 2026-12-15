using MegaCrit.Sts2.Core.Modding;

namespace HiroIronclad;

// Per-account writes only. A local legacy installation may still have the
// previous settings beside its DLL. Read those only when no new data exists.
internal static class UserFiles
{
    internal const string Preferences="visual-settings.json";
    internal static ModStorage Store => ModStorage.For("HiroIronclad");
    internal static string? ReadPreferences()
    {
        var store=Store;
        if(store.Exists(Preferences))
            return store.ReadText(Preferences)??throw new IOException("Unreadable settings");
        return store.ModFolderFileExists(Preferences)?store.ReadModFolderText(Preferences):null;
    }
    internal static void Commit(string next,string? old)
    {
        var store=Store;
        if(old!=null && !store.WriteText(Preferences+".previous",old))
            throw new IOException("Could not back up previous settings");
        if(!store.WriteText(Preferences,next) || store.ReadText(Preferences)!=next)
            throw new IOException("Could not verify saved settings");
    }
}
