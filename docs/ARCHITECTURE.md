# 代码导览

[项目首页](../README.md)　·　[构建指南](BUILD.md)　·　[参与开发](../CONTRIBUTING.md)

## 看一次「扯碎」如何变成三段动作

1. [SignatureCommand](../src/HiroIronclad/SignatureMoves.cs) 观察原版 `AttackCommand.Execute`。只在角色、动画、出牌来源和设置都符合条件时，才挂接起手和命中特效。弱引用表防止给同一条指令重复挂接。
2. `SignatureMoves.Resolve` 把 `TearAsunder` 映射到 `tear`。每个攻击节拍由 `SignatureCast.StartBeat` 递增。第一段使用 `tear`，之后在 `tear_up` 与 `tear_down` 之间交替。段数由原版攻击流程决定。
3. `SignatureMoves.Clip` 添加普通、强化或魔女形态前缀。动画速率跟随游戏速度设置。[SignatureEffects](../src/HiroIronclad/SignatureEffects.cs) 将视觉信息交给 [GDScript 绘制层](../src/HiroIronclad/fx/Combat.gd)。
4. 动作结束时，[HealthStateGraph](../src/HiroIronclad/HealthStateGraph.cs) 和 [PowerStateGraph](../src/HiroIronclad/PowerStateGraph.cs) 根据当前血量与形态选择待机。血量在 25% 及以下进入低血量分支，10% 及以下进入濒危分支。

技能和能力另有时序。可以对照 [SkillMoves](../src/HiroIronclad/SkillMoves.cs) 里的 `BurningPact` 及 [PowerMoves](../src/HiroIronclad/PowerMoves.cs) 里的 `Inflame`。出牌、选择手牌、真正生效有时发生在不同的瞬间。持续效果在 [PowerResponses](../src/HiroIronclad/PowerResponses.cs) 和 [LightPowers](../src/HiroIronclad/LightPowers.cs) 中处理。

## 两个模块怎样一起工作

[角色入口](../src/HiroIronclad/ModEntry.cs) 从模组目录读取转换后的 Spine 资源，初始化界面、社交场景和特效，再安装 Harmony 补丁。角色渲染依赖本机工坊资源。战斗用的 `Hiro.skel` 和商店用的 `Market.skel` 各自从本机资源目录载入。常规代码构建无需运行转换器。

[卡面模块](../src/HiroCards/Init.cs) 有独立入口。[Binding.cs](../src/HiroCards/Binding.cs) 监听卡牌刷新、检查大图和对象池回收。[Art.cs](../src/HiroCards/Art.cs) 维护纹理与卡面布局，[Thumbnails.cs](../src/HiroCards/Thumbnails.cs) 使用可选的缩略图缓存。放大检查走独立的原画路径。

[Duet.HookCards](../src/HiroIronclad/Duet.cs) 只在检测到已加载的 `HiroCards.Catalog` 后才连接双人异画。两个程序集没有互相引用的编译依赖。检测到已启用的旧 CardArtEditor 卡包时，默认让位给它。

[SkinFollow.cs](../src/HiroCards/SkinFollow.cs) 跟随 Skin Changer 的角色和卡面提供者。[CardStyles.cs](../src/HiroCards/CardStyles.cs) 切换典藏、简洁和原版卡图。[Presentation.cs](../src/HiroIronclad/Presentation.cs) 定义三种预设及分类开关，具体战斗效果由 [RuntimeOptions.cs](../src/HiroIronclad/RuntimeOptions.cs) 刷新。

## 修改入口

| 目标 | 从这里读起 | 建议检查 |
| --- | --- | --- |
| 举牌与多段攻击 | [DrawSignals.cs](../src/HiroIronclad/DrawSignals.cs) · [BurstLights.cs](../src/HiroIronclad/BurstLights.cs) | 普通、快速与瞬间模式，目标提前死亡 |
| 遗物栏图标 | [RelicThumbnails.cs](../src/HiroIronclad/RelicThumbnails.cs) · [Duet.cs](../src/HiroIronclad/Duet.cs) | 分别看遗物栏、详情和事件图标，切换角色后重新进入 |
| 死亡、复活、首领演出 | [RepriseBattle.cs](../src/HiroIronclad/RepriseBattle.cs) | 区分实际复活、死亡和战斗结束，避免重复触发 |
| 选人按键与背景 | [UiVisualPatch.cs](../src/HiroIronclad/UiVisualPatch.cs) · [选人脚本](../src/HiroIronclad/ui/selection_background.gd) | 切换屏幕比例、随机按钮和焦点放大 |
| 商店与营火 | [SocialVisualPatch.cs](../src/HiroIronclad/SocialVisualPatch.cs) · [DuetScenes.cs](../src/HiroIronclad/DuetScenes.cs) | 进入场景、离开、重新进入 |
| 跨幕同行 | [Chapters.cs](../src/HiroIronclad/Chapters.cs) · [Homecoming.cs](../src/HiroIronclad/Homecoming.cs) | 继续游戏与结局分支 |
| 音乐切换 | [Music.cs](../src/HiroIronclad/Music.cs) | 普通、首领、魔女与离场恢复 |
| 设置及预览 | [Folio.cs](../src/HiroIronclad/Folio.cs) · [Theater.cs](../src/HiroIronclad/Theater.cs) | 调整强度、关闭预览、重启后读回偏好 |

## 脚本打包

[ScriptPack.cs](../tools/Hiro.Build/ScriptPack.cs) 从 [fx 目录](../src/HiroIronclad/fx) 读取五个运行脚本。编辑时请保留原文件换行。

| 脚本 | 职责 |
| --- | --- |
| `Combat.gd` | 攻击与技能的出招、命中、粒子和残影 |
| `Powers.gd` | 能力牌的光效和持续反馈 |
| `CutIn.gd` | 出牌特写 |
| `Together.gd` | 同行场景、战斗反馈与界面装饰 |
| `Folio.gd` | 演出设置和演出册 |

[灰烬噪声生成器](../tools/Hiro.Build/AshBillows.cs) 用两个固定种子计算 80 × 80 的亮度和透明度数据，构建时填入 `Combat.gd` 的 `ASH_BILLOWS` 占位行。编译后的脚本可复用这两层噪声。修改算法时可以运行 `./build.ps1 -Check` 比对脚本摘要。

[Workshop.cs](../tools/Hiro.Build/Workshop.cs) 校验本机输入，静态读取角色 DLL 内的特写和遗物缓存。打包器重算脚本偏移和校验值，保留原有的额外对齐空间。整个过程只处理本模组的 PCK。

## 游戏内查看

在已启用角色模块的游戏中，从主菜单打开「演出册」即可预览。若游戏控制台可用，下面的命令直接进入相应页面。

| 命令 | 作用 |
| --- | --- |
| `hiro help` | 列出可用页面 |
| `hiro recall` | 死亡回溯 |
| `hiro witch` | 魔女形态 |
| `hiro slam` · `hiro fiend` | 全身撞击、恶魔之焰 |
| `hiro settings` | 演出设置 |
| `hiro close` | 关闭预览 |

预览只用于检查画面。要验证触发时机，仍需在测试对局中实际出牌、受击或复活。
