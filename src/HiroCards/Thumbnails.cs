using Godot;
using System.IO.Compression;
using System.Security.Cryptography;

namespace HiroCards;

// Optional pre-decoded card-size pixels. Never used for the close-up painting.
// Match file identity, byte length and saved time without opening the PNG.
// Some unpackers reset timestamps. In that case verify the file's digest.
internal static class Thumbnails
{
    const string Name="textures.hc";
    static readonly string FilePath=Path.Combine(Catalog.Root,Name);
    static bool unavailable;
    // All Godot image uploads are made on the render caller's main thread.
    // Parse the archive directory once per session. Image.CreateFromData copies
    // its input, so reuse only scratch for the three known payload lengths.
    static ZipArchive? archive;
    static readonly Dictionary<int,byte[]> scratch = new();
    internal static void Close(){
        archive?.Dispose();
        archive=null;
        scratch.Clear();
    }
    internal static Image? Open(string path,int maxWidth)
    {
        if(unavailable)return null;
        try{
            var source=new FileInfo(path);
            if(archive==null){
                if(!File.Exists(FilePath)){unavailable=true;return null;}
                archive=new ZipArchive(new FileStream(FilePath,FileMode.Open,System.IO.FileAccess.Read,
                    FileShare.Read|FileShare.Delete),ZipArchiveMode.Read);
            }
            var record=archive.GetEntry($"v2/{maxWidth}/{source.Name.ToLowerInvariant()}/{source.Length}");
            if(record==null)return null;
            using var stream=record.Open();
            using var data=new BinaryReader(stream);
            var stamp=new DateTime(data.ReadInt64(),DateTimeKind.Utc);
            var sha=data.ReadBytes(32);
            if(Math.Abs((stamp-source.LastWriteTimeUtc).TotalSeconds)>2.01){
                using var check=source.OpenRead();
                if(!sha.AsSpan().SequenceEqual(SHA256.HashData(check)))return null;
            }
            int w=data.ReadUInt16(),h=data.ReadUInt16(),channels=data.ReadByte();
            if(w<=0||w>maxWidth||h<=w||h>2048||channels is not (3 or 4)||
               record.Length!=45L+w*h*channels)return null;
            var length=w*h*channels;
            if(!scratch.TryGetValue(length,out var pixels)){
                pixels=GC.AllocateUninitializedArray<byte>(length);
                if(length is 740880 or 743400 or 6292160)scratch.Add(length,pixels);
            }
            stream.ReadExactly(pixels);
            return Image.CreateFromData(w,h,false,channels==3?Image.Format.Rgb8:Image.Format.Rgba8,pixels);
        }catch(Exception e){
            unavailable=true;
            Close();
            GD.PushWarning($"[HiroCards] Ignoring optional cache, reading PNGs. {e.Message}");
            return null;
        }
    }
}
