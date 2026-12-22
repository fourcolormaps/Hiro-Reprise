# 如果再来一次 · If We Meet Again

**二阶堂希罗 × 樱羽艾玛**　｜　《杀戮尖塔 2》铁甲战士外观 Mod

[Steam 创意工坊 ↗](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993)　·　[2.0.1 更新日志](docs/CHANGELOG.md)　·　[从源码构建](docs/BUILD.md)　·　[代码导览](docs/ARCHITECTURE.md)　·　[授权范围](NOTICE.md)　·　[English](docs/README.en.md)

> 第一幕，希罗和艾玛隔着火堆坐下。下次路过营火时，看看那两杯茶之间，还隔着多远。

选择铁甲战士，和希罗、艾玛一起走过三幕。她们会在营火旁短暂停留，也会在战斗中接住彼此。当游戏中的复活真正发生时，钟盘才会倒转。

本作保留原版卡牌费用、数值与效果，不额外提供复活。免费非官方同人作品，部分美术使用生成式 AI，演出含《魔法少女的魔女审判》剧情暗示。

## 2.0.1 · 斜守

这次希罗收窄了站姿，侧身迎敌。等消耗堆厚一些，再打出「灰烬打击」，看看灰烬如何从脚边卷上剑尖。

这里提供 **2.0.1 源码**。同一套模块兼容正式版和测试版。恐惧模式保留灰度效果，默认显示希罗与艾玛的双人图。

在 [Steam 创意工坊订阅](https://steamcommunity.com/sharedfiles/filedetails/?id=3856561993)，等下载完成，在游戏模组列表中启用想用的模块，按提示重启。两个模块均可独立使用，无需额外前置。

| 模块 | 源码版本 | 内容 |
| --- | --- | --- |
| [HiroIronclad](src/HiroIronclad) | 2.0.1 | 普通、强化和魔女三种形态，48 张牌的专属动作和 90 张牌的对应特效。含商店、营火、遗物外观与三种主题曲编曲 |
| [HiroCards](src/HiroCards) | 2.0.1 | 90 张牌的典藏和简洁插画、六套卡框。搭配角色模块可切换回游戏原版，也可逐张选择四张双人异画 |

### 调整画面

从主菜单打开「希罗演出设置」。可先选完整、精简或极简模式，再逐项调整。设置自动保存。

- **喜欢希罗插画，想用原版卡框**　启用两个模块，在「卡面选择」中选「简洁版 · 原框」。
- **保留出招动作，减少光效**　在「出牌特效」里分别关掉攻击、技能或能力牌的光效。对应牌类的特写也会关闭。
- **只用基础动作**　关闭「卡牌动作总开关」。动作调整在下一场战斗完全生效。

若装过手动版，请先退出游戏，将旧版同名目录备份到 `mods` 之外，避免重复加载。旧版 3.4 卡包启用时，希罗卡面会主动让位。本版在 Windows x64、游戏 v0.111.1 和 v0.115.0 上验证，跨设备联机尚未验证。

## 想看代码

| 从这里开始 | 能看到什么 |
| --- | --- |
| [出牌与动作](src/HiroIronclad/SignatureMoves.cs) | 「扯碎」如何按连击次数换动作，魔女形态如何选择对应动画 |
| [死亡回溯与终场](src/HiroIronclad/RepriseBattle.cs) | 复活、首领终结和无伤胜利如何响应战斗状态 |
| [遗物缩略图](src/HiroIronclad/RelicThumbnails.cs) | 遗物栏与事件界面的图标刷新 |
| [换肤联动](src/HiroCards/SkinFollow.cs) | 如何跟随 Skin Changer 的角色与卡面选择 |
| [卡面绑定](src/HiroCards/Binding.cs) | 卡牌节点反复复用时，如何刷新并释放自定义画面 |
| [选人界面](src/HiroIronclad/ui) | 选人背景的分层、动作与着色器 |

有 PowerShell 7 和 .NET 9 SDK 就能检查脚本及两份模组清单，无需游戏和工坊素材。

```powershell
git clone https://github.com/fourcolormaps/Hiro-Reprise.git
cd Hiro-Reprise
./build.ps1 -Check
```

[构建指南](docs/BUILD.md) 还提供只编译代码、使用本机工坊素材完整重建、比对 254 份内容文件三种用法。GitHub 的源码压缩包不能直接放进 `mods`。

## 署名与许可

**作者　四色地图和GPT-6.3 Astra**

原创代码以 [MIT](LICENSE) 开源。可修改、分发和商用，须按许可保留版权与许可声明。**美术、角色及其设定、音乐和 PV 均不在授权范围内**，仓库也不分发游戏文件、Spine 素材或工坊安装包。

[权利与来源说明](NOTICE.md)　·　[参与开发](CONTRIBUTING.md)　·　[反馈问题](https://github.com/fourcolormaps/Hiro-Reprise/issues)
