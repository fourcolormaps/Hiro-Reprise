using System.Security.Cryptography;
using System.Text;

namespace Hiro.Build;

// Tiny, synthetic two-entry pack. This test runs without a game or Workshop data.
// A 33-byte replacement must shift the next entry by one extra alignment block.
internal static class PackChecks
{
    public static void Run()
    {
        var original = Fixture();
        byte[] changed = Enumerable.Repeat((byte)42, 33).ToArray();
        var patch = new Dictionary<string, byte[]> { ["a.gd"] = changed };
        using var output = new MemoryStream();
        ScriptPack.Rebuild(original, output, patch);
        var bytes = output.ToArray();
        using var reader = new BinaryReader(new MemoryStream(bytes));
        reader.BaseStream.Position = 32;
        if (reader.ReadInt64() != 224 || !bytes.AsSpan(128, 33).SequenceEqual(changed) || bytes[192] != 2)
            throw new InvalidDataException("PCK data alignment regression.");
        reader.BaseStream.Position = 224;
        if (reader.ReadInt32() != 2) throw new InvalidDataException("PCK entry count changed.");
        CheckEntry(reader, "a.gd", 0, changed);
        CheckEntry(reader, "b.gd", 64, [2]);
        if (reader.BaseStream.Position != bytes.Length) throw new InvalidDataException("Extra PCK data.");

        using var identity = new MemoryStream();
        ScriptPack.Rebuild(original, identity, new Dictionary<string, byte[]>());
        if (!original.AsSpan().SequenceEqual(identity.ToArray()))
            throw new InvalidDataException("An unchanged PCK failed to round-trip.");
        var reserved = Fixture(extra: 32);
        using var roundTrip = new MemoryStream();
        ScriptPack.Rebuild(reserved, roundTrip, new Dictionary<string, byte[]> { ["a.gd"] = [1] });
        if (!reserved.AsSpan().SequenceEqual(roundTrip.ToArray()))
            throw new InvalidDataException("Extra PCK padding was lost.");
        using var longer = new MemoryStream();
        ScriptPack.Rebuild(reserved, longer, patch);
        var shifted = longer.ToArray();
        if (BitConverter.ToInt64(shifted, 32) != 256 || shifted[224] != 2)
            throw new InvalidDataException("PCK padding lost after script growth.");

        original[128] ^= 1;
        try
        {
            using var invalid = new MemoryStream();
            ScriptPack.Rebuild(original, invalid, patch);
        }
        catch (InvalidDataException)
        {
            Console.WriteLine("PCK tests passed: byte round-trip, padding, size change and damaged input.");
            return;
        }
        throw new InvalidDataException("Corrupt PCK entry was accepted.");
    }

    private static void CheckEntry(BinaryReader r, string name, long offset, byte[] data)
    {
        if (r.ReadInt32() != 4 || Encoding.ASCII.GetString(r.ReadBytes(4)) != name ||
            r.ReadInt64() != offset || r.ReadInt64() != data.Length ||
            !r.ReadBytes(16).SequenceEqual(MD5.HashData(data)) || r.ReadInt32() != 0)
            throw new InvalidDataException($"Incorrect rebuilt PCK directory entry: {name}");
    }

    private static byte[] Fixture(int extra = 0)
    {
        using var stream = new MemoryStream();
        using var w = new BinaryWriter(stream);
        w.Write("GDPC"u8);
        foreach (int field in new[] { 3, 4, 5, 1, 2 }) w.Write(field);
        w.Write(128L);
        w.Write(192L + extra);
        stream.Position = 128;
        w.Write((byte)1);
        stream.Position = 160 + extra;
        w.Write((byte)2);
        stream.Position = 192 + extra;
        w.Write(2);
        for (int i = 0; i < 2; i++)
        {
            w.Write(4);
            w.Write(Encoding.ASCII.GetBytes(i == 0 ? "a.gd" : "b.gd"));
            w.Write((32L + extra) * i);
            w.Write(1L);
            w.Write(MD5.HashData(new byte[] { (byte)(i + 1) }));
            w.Write(0);
        }
        return stream.ToArray();
    }
}
