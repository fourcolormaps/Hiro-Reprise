using Godot;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Saves;
using System.Security.Cryptography;
using System.Text;

namespace Hiro.Compatibility;

// Compiled separately into both modules so either can still be used alone.
// Resolve the beta storage API at runtime. Even a field typed ModStorage
// would make the public build fail while Harmony enumerates patch types.
internal sealed class AccountFiles
{
    private readonly string folder;
    private readonly Func<string,bool> exists;
    private readonly Func<string,string?> read;
    private readonly Func<string,string,bool> write;
    private readonly Func<string,bool> installed;
    private readonly Func<string,string?> readInstalled;

    internal AccountFiles(string id)
    {
        folder=Path.GetDirectoryName(typeof(AccountFiles).Assembly.Location)!;
        var api=typeof(ModManager).Assembly.GetType("MegaCrit.Sts2.Core.Modding.ModStorage");
        if(api!=null)
        {
            var native=api.GetMethod("For",[typeof(string)])!.Invoke(null,[id])!;
            T Bind<T>(string method) where T:Delegate =>
                api.GetMethod(method,typeof(T).GetMethod("Invoke")!.GetParameters()
                    .Select(p=>p.ParameterType).ToArray())!.CreateDelegate<T>(native);
            exists=Bind<Func<string,bool>>("Exists");
            read=Bind<Func<string,string?>>("ReadText");
            write=Bind<Func<string,string,bool>>("WriteText");
            installed=Bind<Func<string,bool>>("ModFolderFileExists");
            readInstalled=Bind<Func<string,string?>>("ReadModFolderText");
            return;
        }

        // v0.111.1 has account paths but no ModStorage. For these two
        // alphanumeric IDs use the same folder as v0.115, including its suffix.
        if(id is not ("HiroIronclad" or "HiroCards"))throw new ArgumentException(nameof(id));
        string suffix=Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(id)),0,8);
        string root=ProjectSettings.GlobalizePath(UserDataPathProvider.GetAccountScopedBasePath("mod_data"));
        string data=Path.Combine(root,id.ToLowerInvariant()+"-"+suffix,"data");
        exists=name=>File.Exists(Path.Combine(data,name));
        read=name=>File.ReadAllText(Path.Combine(data,name));
        installed=name=>File.Exists(Path.Combine(folder,name));
        readInstalled=name=>File.ReadAllText(Path.Combine(folder,name));
        write=(name,text)=>{
            Directory.CreateDirectory(data);
            string dest=Path.Combine(data,name);
            string temp=dest+"."+Guid.NewGuid().ToString("N")+".tmp";
            try{
                File.WriteAllText(temp,text);
                File.Move(temp,dest,true);
                return true;
            }finally{if(File.Exists(temp))File.Delete(temp);}
        };
    }

    // All current callers use a single file name, never a relative path.
    static string Leaf(string name)=>name is not ("" or "." or "..") &&
        name.IndexOfAny(['/', '\\', ':'])<0 ? name : throw new ArgumentException(nameof(name));
    internal bool Exists(string name)=>exists(Leaf(name));
    internal string? ReadText(string name)=>read(Leaf(name));
    internal bool WriteText(string name,string text)=>write(Leaf(name),text);
    internal bool ModFolderFileExists(string name)=>installed(Leaf(name));
    internal string? ReadModFolderText(string name)=>readInstalled(Leaf(name));
}
