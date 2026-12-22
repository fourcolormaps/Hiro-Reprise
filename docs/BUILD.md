# 从源码构建

[项目首页](../README.md)　·　[代码导览](ARCHITECTURE.md)　·　[English](README.en.md)

对应 `HiroIronclad 2.0.1` 和 `HiroCards 2.0.1`。Steam 工坊与 GitHub 分开更新。若工坊仍为旧版，可先执行前两步。完整重建需要匹配的 2.0.0 或 2.0.1 素材。以下命令在仓库根目录的 PowerShell 7 中执行。

| 目标 | 本机需要准备什么 | 结果 |
| --- | --- | --- |
| 校验发布基线 | .NET 9 SDK | 核对脚本合成结果和两份模组清单 |
| 编译代码 | 另备游戏的 3 个引用程序集 | 两个 DLL 和 8 个脚本及界面文件，供开发检查 |
| 完整重建 | 另备对应版本的本机工坊文件 | 生成独立的 `content` 目录 |
| 逐个比对 | 上述条件和未改动的发布源码 | 逐个核对 254 份文件的路径与 SHA-256 |

参考环境为 Windows x64、PowerShell 7、.NET SDK 9.0.316 和《杀戮尖塔 2》v0.111.1 或 v0.115.0。`global.json` 选择 9.0 系列 SDK。项目无额外 NuGet 包依赖，构建过程不需要启动游戏、Steam、Spine 或 Godot 编辑器。

## 1　无游戏环境也能做的检查

```powershell
./build.ps1 -Check
```

先用临时生成的微型 PCK 测试原样回写、脚本变长后的偏移和损坏输入拦截。然后读取 5 份效果与设置脚本，并在内存中为 `Combat.gd` 生成两层灰烬噪声，加上选人脚本、场景和着色器，一共核对 8 项。还会核对两份模组清单和发布文件列表。该步骤检查发布基线，不会编译依赖游戏的 C#，也不会在引擎内执行脚本。

用原始 SDK 命令也可以运行同一检查。

```powershell
dotnet run --project tools/Hiro.Build -c Release -- check
```

## 2　编译两个模块

将例子中的 `D:\SteamLibrary` 换成自己的 Steam 库路径。

```powershell
$apps = 'D:\SteamLibrary\steamapps'
$data = Join-Path $apps 'common\Slay the Spire 2\data_sts2_windows_x86_64'
./build.ps1 -GameDataDir $data
```

`$data` 必须包含 `sts2.dll`、`GodotSharp.dll` 和 `0Harmony.dll`。也可将本机环境变量 `STS2_DATA_DIR` 指向这个目录。这些文件只用作编译引用，不会复制到构建结果中。

终端会打印 `artifacts/<本次构建标识>/code`。缺少美术、音频、Spine 数据、内嵌特写和遗物缓存，这个目录不能直接安装。只改 C# 时可先用这一步检查编译。

## 3　用本地工坊素材完整重建

先从 [Steam 创意工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993) 取得相应版本。`$content` 应直接包含 `HiroIronclad`、`HiroCards`、`README.txt` 和 `VSCO-2-CE-LICENSE.txt`。若游戏和工坊在不同磁盘，分别指定路径。

```powershell
$content = Join-Path $apps 'workshop\content\2868840\3856561993'
./build.ps1 -GameDataDir $data -ContentDir $content -VerifyRelease
```

`-VerifyRelease` 适用于未改动的发布版。修改代码后，用以下命令构建自己的版本。原始素材的输入校验依然有效。

```powershell
./build.ps1 -GameDataDir $data -ContentDir $content
```

每次执行都创建独立输出。终端显示的 `artifacts/<本次构建标识>/content` 才是完整目录。上一级还有供编译器嵌入的临时特写和遗物缩略图缓存，整个 `artifacts` 都已排除在 Git 之外。测试时建议使用独立的游戏副本，请勿把本地版与订阅版同时启用。构建工具不会写入游戏、工坊或存档目录。

## 4　复核输出

[校验表](../reference/workshop.sha256) 记录 2.0.1 发布版 254 份内容文件，包含 252 份模组文件、玩家说明和采样许可。`-VerifyRelease` 检查结果中的文件集合和每份文件的 SHA-256。关键输出可单独比对。

| 文件 | SHA-256 |
| --- | --- |
| `HiroIronclad.dll` | `9ffd959a7ec277f559042d64fc7ef31f62d298413973e0b23ab15ef89f6d6e19` |
| `HiroCards.dll` | `c20f2295db68efa7fb83c981178ab16523d45a6d27b525ba560910619ee67fe9` |
| `HiroIronclad.pck` | `6ba136bb9fdb0d3ca5faa125a8d91b0099125ff91123c4e8bccf415a704cc1dd` |

### 构建时读了什么

1. `Workshop.cs` 只处理校验表中的文件。它校验工坊角色 DLL，并核对同版本的 PCK。玩家说明从 docs/PLAYER.md 生成。然后用 `PEReader` 静态读取 3 张内嵌特写和 9 份遗物缩略图缓存，不会载入或执行该程序集。两个 DLL 最终都从源码编译。
2. `ScriptPack.cs` 校验并重写本模组的 PCK。5 份特效脚本及 3 份选人界面文件来自本仓库。原包内其他数据沿用本地版本。不会打开游戏本体的 PCK。
3. 角色、卡图、音乐等其余输入按清单复制。不会扫描和复制个人偏好文件或其他 Mod。使用本机素材构建不改变[授权范围](../NOTICE.md)。

### 失败时先看哪里

- 找不到 SDK 时，运行 `dotnet --list-sdks`，确认安装了 SDK 9.0.x。命令行只有运行时无法编译。
- 找不到程序集时，确认传入的是 `data_sts2_windows_x86_64`，并核对游戏版本。
- 输入摘要不一致时，先检查工坊版本、文件完整性与路径。工坊后续版本可能需要匹配的新代码与校验表。
- 脚本摘要不一致时，检查改动与换行符。发布基线保留了部分 GDScript 的原始换行。请勿用编辑器批量规范化。
- 仅 DLL 输出摘要有差异时，核对 SDK、游戏版本和本地源码改动。摘要一致可说明文件内容相同，不能代替其他平台的运行测试。
