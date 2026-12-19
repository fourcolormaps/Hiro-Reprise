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
    // its input, so keep scratch space only for known payload lengths.
    static ZipArchive? archive;
    static readonly Dictionary<int,byte[]> scratch = new();
    internal static void Close(){
        archive?.Dispose();
        archive=null;
        scratch.Clear();
    }
    // v3 contains precisely mip 1 of the corresponding Simple painting.
    // v4 contains the native 420px render of four approved duo paintings.
    // Both formats use a vertical delta to keep the optional archive small.
    // Under 1.1.1, the new entries are ignored. No original is overwritten.
    static Image? ReadFiltered(BinaryReader header,Stream stream,int width,int height,int max,long bytes,int channels)
    {
        if(channels!=3||!(max==1448&&width==724&&height==543||max==1060&&width==530&&height==742||max==420&&width==420&&height==588))return null;
        int stride=width*3,length=stride*height;
        if(bytes!=77L+length)return null;
        var digest=header.ReadBytes(32);
        if(!scratch.TryGetValue(length,out var buf))scratch[length]=buf=GC.AllocateUninitializedArray<byte>(length);
        stream.ReadExactly(buf);
        // The first row is verbatim. Subsequent rows add the corresponding
        // byte of the previous decoded row, with wrapping byte arithmetic.
        AddRows(buf,stride);
        if(!SHA256.HashData(buf).AsSpan().SequenceEqual(digest))
            throw new InvalidDataException("Invalid hand image");
        return Image.CreateFromData(width,height,false,Image.Format.Rgb8,buf);
    }
    static void AddRows(byte[] buf,int stride)
    {
        int step=System.Numerics.Vector<byte>.Count;
        int i=stride;
        for(;i<=buf.Length-step;i+=step){
            var left=new System.Numerics.Vector<byte>(buf,i);
            var up=new System.Numerics.Vector<byte>(buf,i-stride);
            (left+up).CopyTo(buf,i);
        }
        for(;i<buf.Length;++i)buf[i]=unchecked((byte)(buf[i]+buf[i-stride]));
    }
    internal static Image? Open(string path,int maxWidth,bool hand=false)
    {
        if(unavailable)return null;
        try{
            var source=new FileInfo(path);
            if(archive==null){
                if(!File.Exists(FilePath)){unavailable=true;return null;}
                archive=new ZipArchive(new FileStream(FilePath,FileMode.Open,System.IO.FileAccess.Read,
                    FileShare.Read|FileShare.Delete),ZipArchiveMode.Read);
            }
            var key=source.Name.ToLowerInvariant();
            // The filenames of the four optional paintings are shared with
            // solo artwork. Keep them separate, even with identical sizes.
            bool paired=!hand&&maxWidth==420&&key is "dark_embrace.png" or "not_yet.png" or "tank.png" or "twin_strike.png";
            if(key.StartsWith("hiro.",StringComparison.Ordinal))key=key[5..];
            var record=archive.GetEntry($"{(hand?"v3":paired?"v4":"v2")}/{maxWidth}/{key}/{source.Length}");
            if(record==null)return null;
            using var stream=record.Open();
            using var data=new BinaryReader(stream);
            var stamp=new DateTime(data.ReadInt64(),DateTimeKind.Utc);
            var sha=data.ReadBytes(32);
            if(hand||paired||Math.Abs((stamp-source.LastWriteTimeUtc).TotalSeconds)>2.01){
                using var check=source.OpenRead();
                if(!sha.AsSpan().SequenceEqual(SHA256.HashData(check)))return null;
            }
            int w=data.ReadUInt16(),h=data.ReadUInt16(),channels=data.ReadByte();
            if(hand||paired)return ReadFiltered(data,stream,w,h,maxWidth,record.Length,channels);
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
