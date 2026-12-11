# Survivor UI Reborn

[English](README.md) | 简体中文

[![Latest release](https://img.shields.io/github/v/release/linicam/survivor-ui-reborn?label=download&color=2ea44f)](https://github.com/linicam/survivor-ui-reborn/releases/latest)

为 [Azeroth Survivors Reborn](https://azreborn.com/)（AZ Reborn）制作的界面插件：**Survivor UI**，扁平深色风格的战斗界面；**Survivor Plates**，姓名板。支持英文和简体中文。

Survivor UI Reborn 从 morderous 为原版 Azeroth Survivors 制作的 [Survivor UI](https://github.com/morderous/survivor-ui) v3.0.68 分支而来，现作为独立项目为 Reborn 继续开发。本插件由玩家制作，与游戏及其作者无关。

> **不能和原版 Survivor UI 同时安装。** 两者都使用 `SurvivorUI` 和 `SurvivorPlates` 文件夹，装其中一个会替换另一个。

## 安装

1. 从[最新版本](https://github.com/linicam/survivor-ui-reborn/releases/latest)下载 `SurvivorUI-Reborn-vX.Y.Z.zip`。
2. 关闭游戏。如果已经装过 Survivor UI，先备份 AZ Reborn 的 `Interface\AddOns\` 中的 `SurvivorUI` 和 `SurvivorPlates` 文件夹，再删除它们。
3. 把下载的文件解压到 `Interface\AddOns\`，得到 `AddOns\SurvivorUI` 和 `AddOns\SurvivorPlates`。
4. 启动游戏。插件列表里显示 **Survivor UI Reborn** 和 **Survivor Plates Reborn**。

删除这两个文件夹即可卸载；放回备份的文件夹即可恢复原来的版本。

## Survivor UI

**点击小地图旁的 S 按钮**（或输入 `/sui opt`）打开选项：每个部件的开关、外观和大小，以及 **Move UI**（带网格的移动模式）。随时**按住 Alt** 可以看到所有可移动的部件并拖动它们。

### 冒险

- **冒险追踪**（小地图下方，类似大秘境计时器）：区域、剩余生命、已用时间与区域总时长、带首领刻度的加粗进度条，下方一行显示当前或下一个首领和它在本区域首领中的序号（如“卡扎克 3/5”）。也显示英雄难度、本周词缀和无尽模式。
- **守护者**：在首领下方以方块显示，每个巢穴一块，带指向守护者的箭头和距离，以及沉睡、苏醒或几秒后重生。也可在选项中改为列表或计数。
- **射程指示圈**：围绕角色，半径为构筑中射程最远的技能。
- **射程圈上的标记**：小地图上标记的东西都会显示在圈上：宝箱（诅咒宝箱用游戏的诅咒图标，首领宝箱为金色）、守护者、首领、裂隙祭坛和传送门、地精宝库、水晶以及倒地的队友。每个都是对应方向上的图标加距离，默认放大并带发光。
  - 屏幕偏下的目标显示在角色下方的一排，这一排的高度可以自己调。
  - 屏幕外或镜头背后的目标，显示在角色指向它的连线与屏幕边缘的交点。
  - 射程圈和圈上的标记各有独立开关，标记的大小和发光也可以单独设置。
- **首领血条**：屏幕顶部显示所有存活的首领和已苏醒的守护者，带生命值和减益效果，不限距离。点击即可选中。
- **击杀节奏**：冒险追踪时钟旁的光球，把当前击杀速度和你在同一区域、同样词缀下的历史冒险比较。
- **小地图标记**：宝箱和巢穴；超出范围的停在小地图边缘指示方向。游戏自带的小地图和游戏地图（M）标记使用新样式，游戏地图窗口使用 Survivor UI 的样式。

### 构筑

- **构筑列表**：每个技能槽位的图标、等级和伤害占比，包括被动和种族技能；下面是首饰，每件按品质着色并显示属性。
- **升级卡牌**：经典风格。在选项的 Level Up! 中打开 **Reborn analysis** 后，每张卡显示它带来的变化：已有技能显示服务器给出的伤害预览，首饰显示每条属性的差值。
- **经验条**：幸运值，以及每种稀有度卡牌的出现几率。
- **冒险历史**（`/sui history`）：每次冒险结束时的追踪、数据、构筑、伤害、暴击和战利品。
- **首饰收藏**（`/sui collection`）：游戏图鉴中所有的项链、戒指和饰品，已找到的和尚未找到的。
- **指南**（`/sui guide`）：幸运、伤害、暴击、冷却与回响、持续伤害和地面法术在 Reborn 中如何计算。

### 战斗

- **伤害统计**：每个伤害来源一条，显示伤害和占比；悬停查看每秒伤害和暴击。可切换为每秒伤害、最近 30 秒、治疗量、首领战，以及合作模式中的队伍伤害。名称跟随游戏语言，包括 Reborn 自己的技能、宝石、项链和天赋。
- **战斗数字**：显示在角色身旁，每次命中带来源图标和伤害统计中的颜色，暴击在右侧，治疗向上飘，承受伤害向下落。也可以用游戏自带的，或完全关闭。
- **本次冒险面板**：实时显示胜利界面上的数据；以及**最高暴击**框。
- **持续伤害和恐惧计数**：动作条上方显示每个持续伤害技能或恐惧当前作用的敌人数量。

### 框体

- 玩家和目标框体、动作条、增益和减益，排成一行放在角色下方。
- Shift 技能按钮（神圣战马，或冲刺）改为动作条风格，显示充能和下一次充能的剩余时间；可单独移动，也可换回游戏自带的圆形按钮。
- 方形小地图、扁平聊天框、职业颜色的角色面板，以及重新排版技能信息的扁平提示框。
- 合作模式：队伍中每位队友一个框体，显示其身上的护盾。
- 每个部件都可以移动、调整大小和单独设置字体；关闭某个部件后，游戏自带的对应部件会恢复。

## Survivor Plates

- 每个敌人一条细血条，名字在上，生命值在条内。每种敌人有自己的颜色：普通怪红色、精英绿色、巢穴守护者蓝色、首领和裂隙首领紫色、最终首领橙色。精英、守护者和首领头上有骷髅标记。
- **默认显示精英、守护者、首领和裂隙首领的姓名板**；普通怪和友方的关闭。每种都可以在选项的 Nameplates 中或用 `/splates` 单独开关。
- 首领或守护者的姓名板超出屏幕上沿时，压在屏幕顶边、它的正上方显示。
- 人多时首领的姓名板在最前，其次是守护者、精英。目标的姓名板有金色描边并显示减益；鼠标下的姓名板会发光并响应点击。
- 友方姓名板：你的宠物、召唤物和图腾，以及合作模式中按职业着色的队友。

## 常用命令

| 命令 | 作用 |
|---|---|
| `/sui opt` | 选项窗口 |
| `/sui` | 在聊天中列出所有命令 |
| `/sui layout` | 把所有部件放回初始位置 |
| `/sui scale 0.85` | 整个界面的大小，0.6 到 1.4 |
| `/sui center` | 把框体和动作条放回角色下方 |
| `/sui tracker` | 冒险追踪：开或关 |
| `/sui guardians` | 守护者：开或关；`/sui guardians bar` 在方块和列表间切换；`/sui guardians north` 让箭头以北为上 |
| `/sui bosses` | 首领血条：开或关；`/sui bosses elites` 同时列出精英 |
| `/sui meter` | 伤害统计：Survivor UI 的或游戏自带的；`/sui meter now` 打开实时统计 |
| `/sui damage` | 战斗数字：Survivor UI 的或游戏自带的；`/sui damage side` 在角色身旁或敌人头上 |
| `/sui run` | 本次冒险面板：开或关 |
| `/sui build` | 构筑列表：开或关 |
| `/sui pace` | 击杀节奏：开或关 |
| `/sui history` | 冒险历史 |
| `/sui collection` | 首饰收藏 |
| `/sui guide` | 指南 |
| `/sui reborn` | Reborn 诊断；`/sui reborn probe` 打印完整报告 |
| `/sui chat 10` | 聊天文字大小，8 到 18 |
| `/splates guardians`、`bosses`、`rifts`、`elites`、`normal` | 每种敌人的姓名板：开或关 |
| `/splates pets`、`totems`、`party` | 每种友方的姓名板：开或关 |
| `/splates none` | 关闭所有姓名板，或重新开启 |
| `/splates scale 1.3` | 姓名板大小，0.5 到 2 |

## 限制

以下来自游戏客户端，插件无法绕过：

- 姓名板只在角色 20 码内出现。
- 在副本中游戏不提供角色的位置：小地图上没有宝箱和巢穴标记，守护者也没有方向和距离。
- 减益效果只能从当前目标读取，所以只有目标的姓名板显示它们。
- Reborn 不告诉插件某张卡具体给了哪项升级，也不提供每件首饰的精确效果；Survivor UI 只显示等级和游戏自己的合计数值，不做臆测。

## 诊断

发现问题请提交 [issue](https://github.com/linicam/survivor-ui-reborn/issues)。Survivor UI 可以记录冒险用于测试（`/sui reborn record`），详见 [`DIAGNOSTICS.md`](DIAGNOSTICS.md)（英文）。

## 版本

版本号为“主版本.次版本.修订号”，两个 `.toc` 文件相同。正式发布提升主版本或次版本；测试版本提升修订号，作为预发布版本发布。详见 [`docs/RELEASING.md`](docs/RELEASING.md)（英文）。

## 更新记录

见 [`CHANGELOG.zh-CN.md`](CHANGELOG.zh-CN.md)，或 [Releases](https://github.com/linicam/survivor-ui-reborn/releases) 中每个版本的说明。

## 致谢与许可

Survivor UI 和 Survivor Plates 由 morderous 编写（[morderous/survivor-ui](https://github.com/morderous/survivor-ui)）。Survivor UI Reborn 由 linicam 维护。与原版一样以 [GNU GPL v3](LICENSE) 许可发布。
