# If We Meet Again · 如果再来一次

[Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993) · [中文](../README.md) · [License scope](../NOTICE.md)

Hiro Nikaido and Ema Sakuraba accompany the Ironclad through three acts of *Slay the Spire 2*. Watch where they sit at the next campfire. If the game revives the Ironclad, the clock winds back. The mod grants no extra revives and preserves the game's card costs, effects and values.

This free, unofficial fan project contains story hints for *Magical Girl Witch Trials*. Some artwork was made with generative AI.

## Play

Subscribe on Steam, wait for the download, enable the modules you want and restart when prompted. Select the Ironclad. No additional mod is required.

- **HiroIronclad 1.0.0** adds 44 card-specific actions, character and campfire scenes, boss sequences, nine relic visuals, and three arrangements of the theme.
- **HiroCards 1.1.1** replaces 90 card illustrations and uses six frame designs. Enable both modules for four optional duo variants.

Both modules work separately. Avoid duplicate manual and Workshop installations. Custom menus are in Chinese. Open **演出册** for the gallery and music, or **希罗演出设置** for visual and audio settings. The local baseline is Windows x64 with game version 0.115.0. Cross-device multiplayer remains unverified.

## Build

Run from the repository root in PowerShell 7 with the .NET 9 SDK. No third-party packages are needed. The first command checks bundled scripts and manifests without a game installation.

```powershell
./build.ps1 -Check
```

For compilation, point the script at your own game installation. Adjust the Steam library path below. The first build omits assets and is useful for development only.

```powershell
$apps = 'D:\SteamLibrary\steamapps'
$data = Join-Path $apps 'common\Slay the Spire 2\data_sts2_windows_x86_64'
./build.ps1 -GameDataDir $data
```

For a complete local build, supply the corresponding Workshop files. The tool reads the pinned mod resources locally and rebuilds both DLLs and the mod PCK. It writes to a new directory under `artifacts`, leaving the installation untouched.

```powershell
$content = Join-Path $apps 'workshop\content\2868840\3856561993'
./build.ps1 -GameDataDir $data -ContentDir $content -VerifyRelease
```

The release baseline uses SDK 9.0.316. Remove `-VerifyRelease` when testing code changes. Supplying a different Workshop version can still fail the input checks. See the [full build guide](BUILD.md) and [SHA-256 reference](../reference/workshop.sha256).

## Credits and license

**四色地图和GPT-6.3 Astra**

The original software is available under the [MIT License](../LICENSE). Retain the copyright and permission notices. Characters, artwork, animation assets, music, PVs and other non-code media are excluded. The repository contains source code only. See [NOTICE](../NOTICE.md) for attribution and scope.
