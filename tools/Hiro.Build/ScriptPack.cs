using System.Security.Cryptography;
using System.Text;

namespace Hiro.Build;

/// <summary>Assemble the five scripts in the same order as the authoring build.</summary>
internal static class ScriptPack
{
    public static Dictionary<string, byte[]> Assemble()
    {
        var files = new Dictionary<string, byte[]>(StringComparer.Ordinal);
        const string src = "src/HiroIronclad/";
        foreach (var name in new[] { "Combat", "Powers", "CutIn", "Together", "Folio" })
        {
            string path = "HiroIronclad/fx/" + name + ".gd";
            string body = File.ReadAllText("src/" + path);
            if (name == "Combat") body = AshBillows.Expand(body);
            files.Add(path, Encoding.UTF8.GetBytes(body));
        }
        foreach (var name in new[] { "selection_background.gd", "selection_background.tscn", "selection_motion.gdshader" })
            files.Add("HiroIronclad/ui/" + name, File.ReadAllBytes(src + "ui/" + name));
        return files;
    }

    // This reads only the pinned, unencrypted Workshop mod pack, never the game PCK.
    // Keep the file order, padded names and unrelated entries. The Godot v3 directory
    // follows the data, with offsets relative to the 32-byte-aligned data section.
    public static void Rebuild(byte[] original, Stream output, IReadOnlyDictionary<string, byte[]> scripts)
    {
        using var input = new BinaryReader(new MemoryStream(original, writable: false));
        if (input.ReadUInt32() != 0x43504447 || input.ReadInt32() != 3)
            throw new InvalidDataException("Expected a GDPC v3 mod pack.");
        input.BaseStream.Position = 20;
        if (input.ReadInt32() != 2) throw new InvalidDataException("Unexpected PCK flags.");
        long start = input.ReadInt64(), index = input.ReadInt64();
        if (start != 128 || index < start || index > original.Length - 4)
            throw new InvalidDataException("Incorrect PCK offsets.");

        input.BaseStream.Position = index;
        int count = input.ReadInt32();
        if (count is < 1 or > 256) throw new InvalidDataException("Invalid PCK file count.");
        using var writer = new BinaryWriter(output, Encoding.UTF8, leaveOpen: true);
        writer.Write(original.AsSpan(0, (int)start));
        using var table = new MemoryStream();
        using var directory = new BinaryWriter(table);
        directory.Write(count);
        var keys = new HashSet<string>(StringComparer.Ordinal);
        long previousEnd = start;
        for (int i = 0; i < count; i++)
        {
            int n = input.ReadInt32();
            if (n is < 1 or > 1024) throw new InvalidDataException("Invalid PCK name length.");
            byte[] padded = input.ReadBytes(n);
            string name = Encoding.UTF8.GetString(padded).TrimEnd('\0');
            long offset = input.ReadInt64(), length = input.ReadInt64();
            byte[] checksum = input.ReadBytes(16);
            if (input.ReadInt32() != 0 || !keys.Add(name) ||
                offset < 0 || length < 0 || offset > index - start || length > index - start - offset)
                throw new InvalidDataException($"Invalid PCK entry: {name}");

            // This pack stores entries in directory order. Preserve any extra alignment
            // blocks reserved between entries, even if the preceding script was resized.
            long originalStart = start + offset;
            if (originalStart < previousEnd || offset % 32 != 0)
                throw new InvalidDataException($"Unordered or misaligned PCK entry: {name}");
            writer.Write(original.AsSpan((int)previousEnd, (int)(originalStart - previousEnd)));
            previousEnd = (originalStart + length + 31) & ~31L;
            var data = original.AsSpan((int)originalStart, (int)length);
            // MD5 is a field in Godot's file format. The input is verified with SHA-256 first.
            if (!MD5.HashData(data).AsSpan().SequenceEqual(checksum))
                throw new InvalidDataException($"Invalid PCK checksum: {name}");
            if (scripts.TryGetValue(name, out var replacement))
            {
                data = replacement;
                checksum = MD5.HashData(data);
            }
            directory.Write(n);
            directory.Write(padded);
            directory.Write(output.Position - start);
            directory.Write((long)data.Length);
            directory.Write(checksum);
            directory.Write(0);
            writer.Write(data);
            while (output.Position % 32 != 0) writer.Write((byte)0);
        }
        if (input.BaseStream.Position != original.Length || !keys.IsSupersetOf(scripts.Keys))
            throw new InvalidDataException("Incomplete script set or unexpected directory data.");

        if (previousEnd > index) throw new InvalidDataException("Invalid PCK data alignment.");
        writer.Write(original.AsSpan((int)previousEnd, (int)(index - previousEnd)));
        long newIndex = output.Position;
        table.WriteTo(output);
        output.Position = 32;
        writer.Write(newIndex);
        output.Position = output.Length;
    }
}
