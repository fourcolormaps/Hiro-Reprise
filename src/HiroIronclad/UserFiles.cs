using Hiro.Compatibility;

namespace HiroIronclad;

// Per-account writes only. A local legacy installation may still have the
// previous settings beside its DLL. Read those only when no new data exists.
internal static class UserFiles
{
    internal const string Preferences="visual-settings.json";
    private static readonly Lazy<AccountFiles> files=new(()=>new("HiroIronclad"));
    internal static AccountFiles Store => files.Value;
    internal static string? ReadPreferences()
    {
        var store=Store;
        if(store.Exists(Preferences))
            return store.ReadText(Preferences)??throw new IOException("Unreadable settings");
        return store.ModFolderFileExists(Preferences)?store.ReadModFolderText(Preferences):null;
    }
    internal static string? ReadPrevious()
    {
        var storage=Store;
        string file=Preferences+".previous";
        return storage.Exists(file)?storage.ReadText(file):null;
    }
    internal static void Commit(string next,string? old)
    {
        var store=Store;
        if(old==next)return;
        bool valid=true;
        if(old!=null)try{PowerVisualSettings.Read(old,true);}catch{valid=false;}
        if(old!=null && !store.WriteText(Preferences+(valid?".previous":".damaged"),old))
            throw new IOException("Could not back up previous settings");
        if(!store.WriteText(Preferences,next))throw new IOException("Could not write settings");
        if(store.ReadText(Preferences)==next)return;
        if(old!=null)store.WriteText(Preferences,old);
        throw new IOException("Could not verify saved settings");
    }
}
