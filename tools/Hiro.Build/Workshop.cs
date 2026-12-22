using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using System.Security.Cryptography;

namespace Hiro.Build;

/// <summary>A closed list of release inputs. Never enumerate or run an installed mod.</summary>
internal static class Workshop
{
    public const string Hero = "HiroIronclad/HiroIronclad.dll";
    public const string Cards = "HiroCards/HiroCards.dll";
    public const string Pack = "HiroIronclad/HiroIronclad.pck";
    public const string HeroManifest = "HiroIronclad/mod_manifest.json";
    public const string CardsManifest = "HiroCards/HiroCards.json";

    public static Dictionary<string, string> ReadList(string name)
    {
        var entries = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var line in File.ReadLines("reference/" + name + ".sha256"))
        {
            string[] pair = line.Split("  ", 2, StringSplitOptions.None);
            if (pair.Length != 2 || pair[0].Length != 64 || !pair[0].All(char.IsAsciiHexDigit) ||
                pair[1].Split('/').Any(p => p is "" or "." or ".." || p.EndsWith('.') ||
                    !p.All(c => char.IsAsciiLetterOrDigit(c) || c is '.' or '-' or '_')) ||
                !entries.TryAdd(pair[1], pair[0]))
                throw new InvalidDataException($"Invalid or duplicate path in {name}.sha256.");
        }
        return entries;
    }

    public static void RequireDigest(string path, string expected, ReadOnlySpan<byte> bytes)
    {
        string actual = Convert.ToHexStringLower(SHA256.HashData(bytes));
        if (!actual.Equals(expected, StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException($"SHA-256 mismatch for {path}\nExpected {expected}\nReceived {actual}");
    }

    // The caller verifies the whole DLL before extraction. Read only named resources
    // in its PE data, without loading the assembly or invoking any of its code.
    private static void ReadEmbeddedArt(byte[] dll, string work)
    {
        using var pe = new PEReader(new MemoryStream(dll, writable: false));
        var metadata = pe.GetMetadataReader();
        var resourceSection = pe.PEHeaders.CorHeader!.ResourcesDirectory;
        var section = pe.GetSectionData(resourceSection.RelativeVirtualAddress);

        byte[] Read(string name)
        {
            var resource = metadata.ManifestResources.Select(metadata.GetManifestResource)
                .Single(r => r.Implementation.IsNil && metadata.GetString(r.Name) == "HiroIronclad." + name);
            int offset = checked((int)resource.Offset);
            var reader = section.GetReader(offset, resourceSection.Size - offset);
            int length = reader.ReadInt32();
            if (length < 8 || length > reader.RemainingBytes) throw new InvalidDataException(name);
            return reader.ReadBytes(length);
        }

        foreach (string portrait in new[] { "AttackPortrait.png", "SkillPortrait.png", "PowerPortrait.png" })
        {
            var png = Read(portrait);
            if (!png.AsSpan(0, 8).SequenceEqual(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }))
                throw new InvalidDataException($"Not a PNG: {portrait}");
            File.WriteAllBytes(Path.Combine(work, portrait), png);
        }

        string icons = Directory.CreateDirectory(Path.Combine(work, "icons")).FullName;
        string[] relics = ["BlackBlood", "Brimstone", "BurningBlood", "CharonsAshes", "DemonTongue",
                            "PaperPhrog", "RedSkull", "RuinedHelmet", "SelfFormingClay"];
        foreach (string key in relics)
        {
            byte[] thumbnail = Read("Brooch." + key + ".hic");
            if (thumbnail.Length <= 64) throw new InvalidDataException($"Invalid thumbnail: {key}");
            File.WriteAllBytes(Path.Combine(icons, key + ".hic"), thumbnail);
        }
    }

    public static void Prepare(string source, string work, IReadOnlyDictionary<string, byte[]> scripts)
    {
        var entries = ReadList("workshop");
        // The character PCK and embedded art may also come from the verified
        // 2.0.0 build. Require a matching pair, never an arbitrary local DLL.
        var legacy = ReadList("base-2.0.0");
        var sourceHero = File.ReadAllBytes(Path.Combine(source, Hero));
        bool previous = Convert.ToHexStringLower(SHA256.HashData(sourceHero)) == legacy[Hero];
        string output = Path.Combine(work, "content");
        foreach (string path in entries.Keys.OrderBy(p => p is Hero or Pack ? 0 : 1))
        {
            string dest = Path.Combine(output, path);
            Directory.CreateDirectory(Path.GetDirectoryName(dest)!);
            if (path == Cards) continue; // Built from source. No input or reference to the compiled card mod.
            if (path is HeroManifest or CardsManifest)
            {
                File.Copy(Path.Combine("src", path), dest);
                continue;
            }

            byte[] bytes = path switch
            {
                Hero => sourceHero,
                "README.txt" => File.ReadAllBytes("docs/PLAYER.md"),
                _ => File.ReadAllBytes(Path.Combine(source, path))
            };
            RequireDigest(path, previous && (path is Hero or Pack) ? legacy[path] : entries[path], bytes);
            switch (path)
            {
                case Hero:
                    ReadEmbeddedArt(bytes, work);
                    break;
                case Pack:
                    using (var file = File.Open(dest, FileMode.CreateNew, FileAccess.Write))
                        ScriptPack.Rebuild(bytes, file, scripts);
                    break;
                default:
                    File.WriteAllBytes(dest, bytes);
                    break;
            }
        }
        Console.WriteLine("Prepared three portraits and nine relic thumbnails locally. Rebuilt the mod PCK from source scripts.");
    }

    public static void Verify(string content)
    {
        var expected = ReadList("workshop");
        var actual = Directory.EnumerateFiles(content, "*", SearchOption.AllDirectories)
            .Select(f => Path.GetRelativePath(content, f).Replace('\\', '/')).ToHashSet(StringComparer.Ordinal);
        if (!actual.SetEquals(expected.Keys))
            throw new InvalidDataException("Output file list differs from the Workshop release.");
        foreach (var (path, digest) in expected)
            RequireDigest(path, digest, File.ReadAllBytes(Path.Combine(content, path)));
        Console.WriteLine($"Verified {expected.Count} files against the 2.0.1 content manifest (SHA-256).");
    }
}
