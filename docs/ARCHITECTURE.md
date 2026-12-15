# 代码导览

[项目首页](../README.md)　·　[构建指南](BUILD.md)　·　[参与开发](../CONTRIBUTING.md)

## 看一次「扯碎」如何变成三段动作

1. [SignatureCommand](../src/HiroIronclad/SignatureMoves.cs) 观察原版 `AttackCommand.Execute`。只在角色、动画、出牌来源和设置都符合条件时，才挂接起手和命中特效。弱引用表防止给同一条指令重复挂接。
2. `SignatureMoves.Resolve` 把 `TearAsunder` 映射到 `tear`。每个攻击节拍由 `SignatureCast.StartBeat` 递增。第一段使用 `tear`，之后在 `tear_up` 与 `tear_down` 之间交替。段数由原版攻击流程决定。
3. `SignatureMoves.Clip` 添加普通、强化或魔女形态前缀。动画速率跟随游戏速度设置。[SignatureEffects](../src/HiroIronclad/SignatureEffects.cs) 将视觉信息交给 [GDScript 绘制层](../src/HiroIronclad/fx/SignatureVfx.gd)。
4. 动作结束时，[HealthStateGraph](../src/HiroIronclad/HealthStateGraph.cs) 和 [PowerStateGraph](../src/HiroIronclad/PowerStateGraph.cs) 根据当前血量与形态选择待机。血量在 25% 及以下进入低血量分支，10% 及以下进入濒危分支。

技能和能力另有时序。可以对照 [SkillMoves](../src/HiroIronclad/SkillMoves.cs) 里的 `BurningPact` 及 [PowerMoves](../src/HiroIronclad/PowerMoves.cs) 里的 `Inflame`。出牌、选择手牌、真正生效有时发生在不同的瞬间。持续效果在 [PowerResponses](../src/HiroIronclad/PowerResponses.cs) 中处理。

## 两个模块怎样一起工作

[角色入口](../src/HiroIronclad/ModEntry.cs) 从模组目录读取转换后的 Spine 资源，初始化界面、社交场景和特效，再安装 Harmony 补丁。角色渲染依赖本机工坊资源。制作工程为 Spine 3.8.75，运行资源为 4.2.43。常规代码构建无需运行转换器。

[卡面模块](../src/HiroCards/Init.cs) 有独立入口。[Binding.cs](../src/HiroCards/Binding.cs) 监听卡牌刷新、检查大图和对象池回收。[Art.cs](../src/HiroCards/Art.cs) 维护纹理与卡面布局，[Thumbnails.cs](../src/HiroCards/Thumbnails.cs) 使用可选的缩略图缓存。放大检查走独立的原画路径。

[Duet.HookCards](../src/HiroIronclad/Duet.cs) 只在检测到已加载的 `HiroCards.Catalog` 后才连接双人异画。两个程序集没有互相引用的编译依赖。检测到已启用的旧 CardArtEditor 卡包时，默认让位给它。

## 修改入口

| 目标 | 从这里读起 | 建议检查 |
| --- | --- | --- |
| 死亡、复活、首领演出 | [RepriseBattle.cs](../src/HiroIronclad/RepriseBattle.cs) | 区分实际复活、死亡和战斗结束，避免重复触发 |
| 选人按键与背景 | [UiVisualPatch.cs](../src/HiroIronclad/UiVisualPatch.cs) · [选人脚本](../src/HiroIronclad/ui/selection_background.gd) | 切换屏幕比例、随机按钮和焦点放大 |
| 商店与营火 | [SocialVisualPatch.cs](../src/HiroIronclad/SocialVisualPatch.cs) · [DuetScenes.cs](../src/HiroIronclad/DuetScenes.cs) | 进入场景、离开、重新进入 |
| 跨幕同行 | [Chapters.cs](../src/HiroIronclad/Chapters.cs) · [Homecoming.cs](../src/HiroIronclad/Homecoming.cs) | 继续游戏与结局分支 |
| 音乐切换 | [Music.cs](../src/HiroIronclad/Music.cs) | 普通、首领、魔女与离场恢复 |
| 设置及预览 | [Folio.cs](../src/HiroIronclad/Folio.cs) · [Theater.cs](../src/HiroIronclad/Theater.cs) | 调整强度、关闭预览、重启后读回偏好 |

## 脚本打包

[ScriptPack.cs](../tools/Hiro.Build/ScriptPack.cs) 按下表拼接 [fx 目录](../src/HiroIronclad/fx) 的源文件。后续片段共享首个脚本的基类与成员，单独加载这些片段会缺少上下文。

| 运行脚本 | 依次合入的源文件 |
| --- | --- |
| `Combat.gd` | `SignatureVfx` → `SkillVfx` |
| `Powers.gd` | `SignatureVfx` → `SkillVfx` → `PowerVfx` |
| `CutIn.gd` | `CutIn` |
| `Together.gd` | `Duet` → `Reprise` → `Ornaments` |
| `Folio.gd` | `Folio` |

[Workshop.cs](../tools/Hiro.Build/Workshop.cs) 校验本机输入。新的脚本可以改变长度，打包器会重算条目偏移、填充、条目校验值和目录位置。原版游戏资源包不参与这个过程。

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
