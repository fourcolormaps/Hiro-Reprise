using System.Text.Json;
using Hiro.Build;

static void CheckBaseline(IReadOnlyDictionary<string, byte[]> scripts)
{
    var reference = Workshop.ReadList("scripts");
    if (!reference.Keys.ToHashSet().SetEquals(scripts.Keys))
        throw new InvalidDataException("Unexpected script set.");
    foreach (var (name, bytes) in scripts)
        Workshop.RequireDigest(name, reference[name], bytes);

    var release = Workshop.ReadList("workshop");
    if (release.Count != 254 || new[] { Workshop.Hero, Workshop.Cards, Workshop.Pack }.Any(k => !release.ContainsKey(k)))
        throw new InvalidDataException("Incomplete release manifest.");
    foreach (var name in new[] { Workshop.HeroManifest, Workshop.CardsManifest })
    {
        byte[] bytes = File.ReadAllBytes(Path.Combine("src", name));
        Workshop.RequireDigest(name, release[name], bytes);
        using var doc = JsonDocument.Parse(bytes);
        var mod = doc.RootElement;
        if (mod.GetProperty("id").GetString() != name.Split('/')[0] ||
            mod.GetProperty("version").GetString() != "2.0.1" || mod.GetProperty("min_game_version").GetString() != "0.111.1" || mod.GetProperty("affects_gameplay").GetBoolean())
            throw new InvalidDataException($"Unexpected visual mod identifier or flags: {name}");
        Console.WriteLine($"{mod.GetProperty("id")} {mod.GetProperty("version")}");
    }
    Console.WriteLine($"Release check passed: {scripts.Count} packaged script/UI files, 2 manifests, {release.Count} reference paths.");
}

try
{
    switch (args)
    {
        case ["check"]:
            PackChecks.Run();
            CheckBaseline(ScriptPack.Assemble());
            break;
        case ["scripts", var folder]:
            foreach (var (path, data) in ScriptPack.Assemble())
            {
                string dest = Path.Combine(folder, path);
                Directory.CreateDirectory(Path.GetDirectoryName(dest)!);
                File.WriteAllBytes(dest, data);
            }
            break;
        case ["prepare", var work, var workshop]:
            Workshop.Prepare(workshop, work, ScriptPack.Assemble());
            break;
        case ["verify", var content]:
            Workshop.Verify(content);
            break;
        default:
            throw new ArgumentException("Run build.ps1 from the repository root. See docs/BUILD.md.");
    }
    return 0;
}
catch (Exception ex)
{
    Console.Error.WriteLine("Hiro.Build: " + ex.Message);
    return 1;
}
