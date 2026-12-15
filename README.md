# 如果再来一次 · If We Meet Again

**二阶堂希罗 × 樱羽艾玛**　｜　《杀戮尖塔 2》铁甲战士外观 Mod

[Steam 创意工坊 ↗](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993)　·　[从源码构建](docs/BUILD.md)　·　[代码导览](docs/ARCHITECTURE.md)　·　[授权范围](NOTICE.md)　·　[English](docs/README.en.md)

> 第一幕，希罗和艾玛隔着火堆坐下。下次路过营火时，看看那两杯茶之间，还隔着多远。

选择铁甲战士，和希罗、艾玛一起走过三幕。她们会在营火旁短暂停留，也会在战斗中接住彼此。当游戏中的复活真正发生时，钟盘才会倒转。

本作保留原版卡牌费用、数值与效果，不额外提供复活。免费非官方同人作品，部分美术使用生成式 AI，演出含《魔法少女的魔女审判》剧情暗示。

## 想玩这一版

在 [Steam 创意工坊订阅](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993)，等下载完成，在游戏模组列表中启用想用的模块，按提示重启。两个模块均可独立使用，无需额外前置。

| 模块 | 版本 | 内容 |
| --- | --- | --- |
| [HiroIronclad](src/HiroIronclad) | 1.0.0 | 15 张攻击、14 张技能、15 张能力牌的专属动作。双人选人、商店、营火、首领演出、9 件遗物外观与 3 种主题曲编曲 |
| [HiroCards](src/HiroCards) | 1.1.1 | 90 张全幅卡面、6 套卡框。两个模块同时启用时，还可以逐张切换 4 张双人异画 |

第一次进游戏，可以先打开主菜单的「演出册」看「死亡回溯」。在「希罗演出设置」里可以切换选人背景、调整特效与音量。改动卡图或选人背景后建议重启。

若装过手动版，请先退出游戏，将旧版同名目录备份到 `mods` 之外，避免重复加载。旧版 3.4 卡包启用时，希罗卡面会主动让位。本版在 Windows x64、游戏 v0.115.0 上验证，跨设备联机尚未验证。

## 想看代码

| 从这里开始 | 能看到什么 |
| --- | --- |
| [出牌与动作](src/HiroIronclad/SignatureMoves.cs) | 「扯碎」如何按连击次数换动作，魔女形态如何选择对应动画 |
| [死亡回溯与终场](src/HiroIronclad/RepriseBattle.cs) | 复活、首领终结和无伤胜利如何响应战斗状态 |
| [卡面绑定](src/HiroCards/Binding.cs) | 卡牌节点反复复用时，如何刷新并释放自定义画面 |
| [选人界面](src/HiroIronclad/ui) | 选人背景的分层、动作与着色器 |

有 PowerShell 7 和 .NET 9 SDK 就能检查脚本及两份模组清单，无需游戏和工坊素材。

```powershell
git clone https://github.com/fourcolormaps/Hiro-Reprise.git
cd Hiro-Reprise
./build.ps1 -Check
```

[构建指南](docs/BUILD.md) 还提供只编译代码、使用本机工坊素材完整重建、比对 147 份发布文件三种用法。GitHub 的源码压缩包不能直接放进 `mods`。

## 署名与许可

**作者　四色地图和GPT-6.3 Astra**

原创代码以 [MIT](LICENSE) 开源。可修改、分发和商用，须按许可保留版权与许可声明。**美术、角色及其设定、音乐和 PV 均不在授权范围内**，仓库也不分发游戏文件、Spine 素材或工坊安装包。

[权利与来源说明](NOTICE.md)　·　[参与开发](CONTRIBUTING.md)　·　[反馈问题](https://github.com/fourcolormaps/Hiro-Reprise/issues)
