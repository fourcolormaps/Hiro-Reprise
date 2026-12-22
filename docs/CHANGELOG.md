# 2.0.1 · 双版本适配

- 正式版 v0.111.1 与测试版 v0.115.0 共用同一组角色和卡面文件。两个版本读写同一账号下的希罗演出设置。
- 修复恐惧模式选中希罗时只显示暗背景的问题。默认使用希罗和艾玛双人图，保留恐惧模式的灰度效果。关闭双人选人画面后仍可使用单人王座图。
- 根据屏幕比例调整双人图的位置，减少窄屏裁脸。测试版的 Blitz 选人也遵循双人开关。
- 兼容正式版的卡牌详情和升级预览、商店关闭、战斗目标、特效与首领击杀演出接口。

# 2.0.0 · 斜守

**HiroIronclad 2.0.0 · HiroCards 2.0.0**　｜　[构建指南](BUILD.md) · [English](README.en.md)

GitHub 提供源码和开发文档，Steam 创意工坊单独更新。

谢谢大家试玩，也谢谢你们指出希罗的站姿、卡框和遗物图标的问题。这次可以先打出一张「灰烬打击」，看看脚边的灰烬怎么卷上剑尖，再随着剑锋飞向敌人。

## 战斗与演出

- 希罗换上新的「斜守」战斗立绘。双脚收近，身体略微转向画面，目光依然看向敌人。重做了举牌、收招、格挡、破防、受击和复活之间的动作衔接。
- 48 张牌拥有专属动作，新增「灰烬打击」「彼岸咆哮」「破灭」「倾泻」。其余 42 张铁甲战士卡牌沿用通用动作，90 张牌都配有对应特效。
- 普通、强化、魔女三种形态的光效逐级增强。「双重打击」一去一回，「恶魔之焰」跟随实际攻击次数出剑。部分能力会在生效期间留下常驻效果。
- 商店里，希罗会一手提包，一手接花。

## 卡面与设置

- 想看清卡牌文字，可以打开「希罗演出设置 → 卡面选择」，选「简洁版 · 原框」。保留希罗插画，换回游戏原版卡框。也可以选择完整版或游戏原版。
- 新增完整、精简、极简三种预设。攻击、技能、能力牌的光效可分别开关，设置自动保存。只想看动作时，在「出牌特效」里关闭对应光效即可。

## 修复与优化

- 修复部分遗物在详情页已换图、遗物栏仍显示原图的问题。
- 改善与 Skin Changer 同时启用时的选人稳定性，以及切换角色外观时的卡面联动。
- 调整首次出牌时的资源准备，减少多段攻击和常驻光效叠加时的重复绘制。

本次更新只调整视听表现，卡牌效果和战斗规则保持原样。

## If We Meet Again · v2.0.0

- Hiro now fights in a narrower, three-quarter stance. We reworked transitions between raising a card, striking, blocking, taking hits and recovering. Look for a new flower scene at the shop.
- All 90 Ironclad cards have visual effects. 48 have dedicated moves. Multi-hit effects follow actual hits, and the effects change across three forms.
- For a clearer card frame, choose 希罗演出设置 → 卡面选择 → 简洁版 · 原框. You can keep the art and use the original frames. Three presets and separate Attack, Skill and Power effects let you tune the visuals.
- Fixed relic thumbnails, improved character selection and card art switching with Skin Changer, and reduced redundant effects. Gameplay is unchanged.
