# Card Tactics Prototype — Codex 开发说明与路线图

> 仓库：`Hisery123/card-tactics-prototype`  
> 引擎：Godot 4.7.x  
> 当前阶段：规则原型已跑通，下一步优先从 2D 战场迁移到 2.5D 灰盒战场。  
> 本文是给 Codex/后续开发者的项目约束文档。开始编码前请先完整阅读，不要自行改写核心规则。

---

## 0. 一句话说明我们在做什么

这是一个“卡牌规划 + 无格战棋”的游戏原型。

它不是传统六边格战棋，也不是传统先攻制回合战斗。玩家和敌人每轮围绕两个固定的**行动拍**进行规划；双方在同一个行动拍内尽量同步开始行动，移动、弹体等阻塞动作结束后再进行该拍的统一伤害结算。

长期目标不是只做一套固定关卡，而是把底层逐步数据化，最终发展出类似《魔兽争霸 III》世界编辑器的创作工具：玩家可以制作卡牌/技能、角色、敌人、地图、关卡、触发器和剧情。

当前不要直接做编辑器。先把游戏本体做成“编辑器以后可以调用”的数据驱动规则引擎。

---

# 1. 不允许误解的核心规则

## 1.1 战场

- 最终方向：**2.5D**。
- 世界使用 3D 场景、3D 碰撞、3D 寻路和 3D 模型。
- 摄像机是固定或受限的斜俯视战术摄像机。
- 卡牌、行动拍槽、状态栏继续使用 2D `Control/CanvasLayer` UI。
- 核心移动平面使用 **X/Z**；Y 作为高度。
- 不使用六边格或方格。
- 后续可以有墙体、障碍、射线阻挡、高低差等，但第一阶段只做灰盒迁移。

## 1.2 一个规划轮有两个固定行动拍

固定存在：

```text
行动拍 1
行动拍 2
```

不要做传统 initiative / speed queue，不要自行加入先攻顺序。

双方在行动拍 1 中执行各自该拍的计划，拍结束后再进入行动拍 2。

## 1.3 普通攻击的特殊规则

普通攻击采用“锁定目标 + 整拍攻击窗口”。

规划阶段：

- 可以锁定当前攻击范围外的敌人。
- 不能因为目标此刻不在范围就拒绝规划。

结算该攻击所在行动拍时：

1. 行动拍开始即开启攻击窗口。
2. 如果目标开始时已经在范围内，攻击可触发。
3. 如果开始时不在范围内，则在整个行动拍持续检查。
4. 只要该目标在本行动拍内**曾经进入攻击范围一次**，攻击触发一次。
5. 同一张普通攻击最多触发一次。
6. 整拍从未进入攻击范围才算落空。

这一规则是同步移动博弈的核心，迁移到 2.5D 时必须保留。

## 1.4 同步结算

一个行动拍的基本结构目前是：

```text
双方该拍开始
↓
启动双方动作
↓
等待移动 / 弹体 / 其他 blocking action
↓
额外等一个物理帧以完成攻击窗口最后检查
↓
关闭该拍攻击窗口
↓
将该拍已经命中的伤害统一应用
↓
进入下一行动拍
```

不要改成“谁函数先调用谁先造成伤害”。

同一拍双方已经成立的致命伤害允许同时生效。

---

# 2. 重要概念纠正：基础牌、瞬发牌、速攻牌不是一回事

这是项目目前最重要的术语修正。旧代码中的 `TimingType.NORMAL / QUICK` 只能视为临时实现，语义不完整，后续必须迁移。

## 2.1 基础牌 / 普通规划牌

基础牌是在规划阶段放入某个行动拍的主要行动。

目前示例：

- 基础移动
- 普通攻击
- 秘术射击

一个规划轮有两个行动拍。

## 2.2 瞬发牌（Instant）——规划阶段就与基础牌一起盖入行动拍

**瞬发牌不是速攻牌。**

瞬发牌在“开始结算之前”就已经被玩家规划并盖下。

当前设计目标：

```text
行动拍 1
├── 基础牌
└── 瞬发牌（可选）
```

现阶段预计一个行动拍在规划阶段**最多盖 2 张牌**。

如果某行动拍中有两张牌，则在该行动拍结算时，按照玩家的**盖牌顺序依次执行**。

因此 ActionSlot 已经设计了一个必要交互：

- 当该行动拍只有 0 或 1 张牌：左键不做任何事。
- 当该行动拍有至少 2 张牌：左键改变**同一个行动拍内部**的牌序。
- 左键绝对不是交换“行动拍 1”和“行动拍 2”。

目前还没有任何真正的瞬发牌，所以暂时不要实现完整瞬发规则，只保留数据模型和 ActionSlot 的内部顺序能力。

### 未决定事项

当双方同一行动拍都各自有两张规划牌时，双方子步骤如何精确交织，目前尚未最终定案。

Codex **不得自行发明**例如玩家第一张→敌人第一张→玩家第二张→敌人第二张、玩家两张全部做完再敌人、或按速度排序等规则。这部分必须等产品规则另行确认。

## 2.3 速攻牌（Quick / Reaction）——行动拍结算过程中才决定是否打出

**速攻牌是在行动拍已经开始结算之后，玩家才根据当时局势决定是否使用的牌。**

例如未来：

```text
行动拍 1 正在结算
↓
敌人开始移动
↓
出现一个响应机会
↓
玩家决定是否打出速攻牌
```

它不是规划阶段与基础牌一起盖下的牌。

速攻牌未来会进入独立的“响应窗口 / 临时槽位 / 响应命令”体系，而不是直接等同于行动拍内的瞬发叠牌。

典型未来案例：借机攻击式响应、第一段技能命中后生成二段技能速攻牌、当前拍立即使用或按规则保留若干行动拍后过期。

未来建议建立：

```text
ResponseWindow
QuickCardCommand
TemporaryCardLifetime
TriggerCondition
```

但是**现在不要实现**。先完成 2.5D 和统一 Command 架构。

---

# 3. 当前仓库已经具备的系统

不要重复造轮子。先阅读现有实现。

主要文件：

```text
resources/card_data.gd
scripts/card_command.gd
scripts/card_effect_resolver.gd
scripts/battle_manager.gd
scripts/player.gd
scripts/enemy.gd
scripts/card_view.gd
scripts/aim_preview.gd
scripts/hand_manager.gd
scripts/action_slot.gd
scripts/action_slots_manager.gd
scripts/battle_ui.gd
cards/basic_move.tres
cards/basic_attack.tres
cards/ez_q.tres
```

## 3.1 CardData

`CardData` 是“这张卡是什么”的静态资源。目前包含 ID、名称/描述/图标、Category、TargetingType、EffectType、TimingType（语义待修正）、是否占行动槽、临时保留拍数、damage/healing/shield、range_distance/move_distance、projectile_scene/speed/width、custom_effect_script。

Godot Inspector 目前就是第一版内部卡牌编辑器。

## 3.2 CardCommand

`CardCommand` 表示“一次已经确认的具体用牌命令”。目前包含 `card_data`、`caster`、`slot_index`、`target_unit`、`target_position`、`direction`、`frozen_aim_state`、`extra_data` 和 CommandState。

注意：当前 `CardCommand` 仍使用 `Node2D + Vector2`，这是迁移到 2.5D 时必须处理的技术债。

最终 2.5D 世界命令应使用 3D 世界表示：caster/target 为 3D 战斗实体，position 为 Vector3，direction 为 Vector3（通常约束在 XZ 平面）；卡面仪表盘仍然使用 2D normalized AimState。

不要把卡面 AimPreview 也改成 3D UI。

## 3.3 CardEffectResolver

Resolver 已经开始承担 `CardCommand -> CardData.effect_type -> MOVE / LOCKED_ATTACK / PROJECTILE / HEAL / CUSTOM`。

长期原则：

```text
CardData = 内容
CardCommand = 一次具体意图
CardEffectResolver = 解释并执行内容
Combatant = 提供移动/受伤/攻击窗口等角色基础能力
BattleManager = 管行动拍和同步结算
```

## 3.4 CardView / HandManager / AimPreview

已经实现 CardData 自动生成卡面、单击选牌、选中牌升起和轻微放大、单选/取消、世界瞄准与卡牌微型仪表盘共享同一份 AimState、确认命令后冻结仪表盘快照、冻结后的卡面进入对应 ActionSlot。

2.5D 迁移时尽量保留这套 2D UI。

## 3.5 ActionSlot

ActionSlot 是一个“行动拍的卡牌容器”，不是单纯只能放一张牌的框。长期需要支持基础牌 + 瞬发牌。

当前必须保持：右键逐张弹出直到空；左键只改同一个行动拍内部牌序；绝不交换两个行动拍本身。

## 3.6 当前 BattleManager 的已知技术债

目前 Player 侧已经部分使用 `CardCommand + CardEffectResolver`，Enemy 侧仍有旧式 `enemy_actions: Array[Dictionary] / enemy.plan_round() / enemy.execute_managed_action(...)`。

所以现在是“新旧并存”的迁移状态。

不要在 2.5D 第一步顺手把所有系统同时重写。先建立可运行的 2.5D 战场，再逐层迁移。

---

# 4. Codex 开发原则

1. 一次只做一个明确阶段，不做大爆炸式重构。
2. 在 2.5D 达到功能等价之前，不删除现有 `battlefield.tscn`，不破坏现有卡牌资源，不立即把 2.5D Scene 设成唯一入口。
3. 建议开发分支：`feature/2-5d-migration`。
4. 不把具体技能名写进核心系统。禁止继续增长 `select_fireball()/execute_fireball()` 一类路径。
5. UI 不是真实游戏状态来源。ActionSlot/CardView 只显示真实命令。
6. 如果遇到本文标记“未决定”的规则，留 TODO、给最小接口，不猜规则、不做不可逆设计。

---

# 5. 当前第一优先任务：迁移到 2.5D

## Milestone 2.5D-01 — 只建立平行的 3D 灰盒战场

**第一步 Codex 只做这一项。不要立刻迁移全部卡牌逻辑。**

目标：证明 Godot 3D 战场、固定战术摄像机和鼠标落点可以工作。

### 新建

建议：

```text
scenes/battlefield_25d.tscn
scripts/battlefield_25d.gd
```

场景建议：

```text
Battlefield25D (Node3D)
├── WorldEnvironment（可选）
├── DirectionalLight3D
├── Ground
│   ├── MeshInstance3D
│   └── StaticBody3D
│       └── CollisionShape3D
├── CameraRig (Node3D)
│   └── Camera3D
├── Player3D (CharacterBody3D)
│   ├── MeshInstance3D / 简单胶囊
│   └── CollisionShape3D
├── Enemy3D (CharacterBody3D)
│   ├── MeshInstance3D / 简单胶囊
│   └── CollisionShape3D
└── TargetMarker3D
```

### 摄像机

第一版固定斜俯视，透视摄像机即可，大约 35°~60°俯角、水平旋转约 45°。不要做复杂旋转、缩放和边缘滚屏。

### 鼠标

实现：

```text
屏幕鼠标位置
↓
Camera3D.project_ray_origin()
Camera3D.project_ray_normal()
↓
PhysicsDirectSpaceState3D.intersect_ray()
↓
获得 Ground 上 Vector3
↓
TargetMarker3D 移动到该点
```

先只显示目标点，不执行真正移动。

### 验收

- `battlefield_25d.tscn` 能独立运行。
- 能看到地面、Player、Enemy。
- 摄像机具有明确的 2.5D 战术视角。
- 鼠标指向地面时能得到正确 3D 落点并移动 TargetMarker。
- 旧 `battlefield.tscn` 仍可运行。
- 本阶段不要改 CardCommand、Resolver、BattleManager 的核心规则。

完成后提交：

```text
feat: add parallel 2.5D graybox battlefield
```

然后停止，等待下一步。

---

# 6. 2.5D 后续迁移阶段

## Milestone 2.5D-02 — 3D Player 移动

建立 `Player3D` 的基础能力：XZ 平面移动、CharacterBody3D、velocity、stopping distance、action_finished signal。暂时可以由右键测试，不必先接卡牌。

验收：Player3D 从 A 点走到 3D 目标点。

## Milestone 2.5D-03 — CardCommand 迁移到 3D 世界坐标

当前 CardCommand 的 Node2D、Vector2 target_position 和 Vector2 direction 迁移为 2.5D 世界表示。

建议最终：

```text
caster: Node3D / Combatant
target_unit: Node3D / Combatant
target_position: Vector3
direction: Vector3
```

方向通常投影到 XZ 平面。`frozen_aim_state` 仍然是 2D 卡面数据。

## Milestone 2.5D-04 — 3D TargetingController

把目前散落在 Player 内的瞄准逻辑抽成统一控制器：selected_card、caster、targeting_type、world_mouse_position、target_unit、direction、in_range、aim_state。

它同时驱动 3D 世界技能范围、3D 瞄准指示、CardView AimPreview 和最终 CardCommand。

## Milestone 2.5D-05 — 三张现有牌功能等价迁移

按顺序迁移 `basic_move`、`basic_attack`、`ez_q`。

MOVE：目标为地面 Vector3，距离按 XZ 平面计算，后续再接 NavigationAgent3D。

LOCKED_ATTACK：3D 范围圈，仍允许规划时锁范围外敌人，整拍持续检测目标是否进入范围。

PROJECTILE：迁移为 3D projectile，沿 Vector3 direction 飞行，命中第一个合法敌人，弹体完成前属于 blocking action。

完成这一阶段后，2.5D 版本应与现有 2D 原型基本玩法等价。

---

# 7. 2.5D 功能等价之后的架构计划

## Milestone A — Enemy 全面 CardCommand 化

目标：`AI -> 选择 CardData -> 生成 CardCommand -> CardEffectResolver -> BattleManager`。玩家和 AI 必须使用同一套规则。

## Milestone B — 删除 legacy Dictionary Action

当 Player 和 Enemy 都完全使用 CardCommand 后，删除 enemy_actions Dictionary、get_action_at、execute_managed_action(Dictionary) 和确认无引用后的旧 ActionType 特化分支。BattleManager 最终只处理 Command。

## Milestone C — ActionBeatPlan：真正的数据行动拍

不要让 ActionSlot UI 自己成为计划数据。建议创建：

```text
ActionBeatPlan
├── beat_index
└── planned_commands: Array[CardCommand]
```

固定两个 ActionBeatPlan。每拍规划阶段最多 2 张牌，目标组合目前是基础牌 + 可选瞬发牌，内部顺序就是执行顺序。ActionSlot 只观察/编辑 ActionBeatPlan。

右键弹出和左键换序都必须同步真实命令数组。

## Milestone D — 瞬发牌（Instant）

等 ActionBeatPlan 稳定后实现。初版目标是基础牌 + 可选瞬发牌，两张按计划顺序执行。

需要新增正确的 CardData 语义，不能继续把瞬发与速攻塞进同一个 `QUICK` 枚举。

推荐把“什么时候打出”和“占什么规划位置”拆成两个维度，而不是一个 enum 强行表达所有情况，例如概念上：

```text
play_window:
- PLANNING
- RESOLUTION_RESPONSE

planned_role:
- PRIMARY
- INSTANT
- NONE
```

最终命名可调整，但语义必须区分。

## Milestone E — 速攻牌 / ResponseWindow

在瞬发牌之后做。

速攻牌不在规划阶段预先盖下，而是在某个行动拍结算过程中出现可响应窗口后才决定是否使用；可以有独立响应槽/响应队列，可以是生成的临时牌，可以有 `retain_beats` 生命周期。

需要：

```text
ResponseWindow
ResponseContext
QuickCardCommand
TemporaryCardLifetime
```

不要把速攻牌直接 append 到事前的 ActionBeatPlan 里当作普通瞬发牌。

## Milestone F — StatusEffect

实现护盾、定身、减速、易伤、中毒、标记、Buff/Debuff、持续 N 行动拍和事件触发状态。状态也应数据化。

## Milestone G — CharacterData + Combatant

最终 Player 与 Enemy 不应是两套完全不同的实体。建议：

```text
Combatant3D
├── CharacterData
├── Deck
├── Hand/Resources
├── StatusContainer
└── Controller
    ├── HumanController
    └── AIController
```

---

# 8. 原型内容阶段

底盘稳定后再做 5~10 张真正不同的测试牌，用来证明框架，而不是做大量内容。

建议至少覆盖 MOVE、LOCKED_ATTACK、PROJECTILE、AREA、DASH、HEAL/SHIELD、ApplyStatus、一张瞬发牌、一张速攻牌、一张“生成另一张牌”的技能。

然后做一个完整的小型 2.5D 战斗关卡。

---

# 9. 长期：Warcraft III 式创作编辑器

这是长期方向，不是近期任务。原则是：**先把我们自己开发内容的内部工具做成熟，再开放给玩家。**

## 9.1 Card / Skill Editor

未来不只是填几个伤害数字，而是 Effect Graph，例如：Cast -> Dash -> Hit Unit? -> Deal Damage -> Generate Card -> Retain 3 Beats。

通用节点包括 DealDamage、Heal、Shield、Move、Dash、Knockback、SpawnProjectile、ApplyStatus、RemoveStatus、GenerateCard、DrawCard、Discard、Conditional、Random、Wait、OpenResponseWindow。极特殊机制允许 `CUSTOM` 脚本扩展。

## 9.2 Character Editor

创建英雄、普通敌人、Boss、属性、牌组、被动、AI Profile、模型/动画。

## 9.3 Map Editor

2.5D/3D 地图编辑：地形、墙、门、高台、障碍物、出生点、单位、交互物、Trigger Region。

## 9.4 Trigger Editor

类似 Warcraft III 的 Event / Condition / Action，例如单位进入区域 + 玩家持有钥匙 -> 打开大门/播放对话/生成敌人/给予卡牌。

## 9.5 Story Editor

对话、角色、分支选择、条件、变量、任务、战斗切入、镜头事件。

---

# 10. 暂时不要做的东西

当前阶段不要优先联机、正式美术、大规模地图、大量英雄、数值平衡、完整剧情、完整 Mod 打包器、完整世界编辑器、高级 3D 动画系统、复杂高低差规则。

先证明：

```text
2.5D 战场
+
CardCommand
+
CardEffectResolver
+
两个行动拍
+
规划内瞬发扩展能力
+
结算中速攻扩展能力
```

这一套底盘是稳定和有趣的。

---

# 11. Codex 每次提交前的检查清单

1. 当前任务是否只完成一个 Milestone？
2. 是否无意改变了游戏核心规则？
3. 是否把具体技能名写进 Player/BattleManager？
4. 是否让 UI 成为了真实游戏状态来源？
5. 旧 2D 可回退版本是否仍可找到？
6. 新代码是否尽量 typed GDScript？
7. 是否出现新的 Godot parse error？
8. 现有三张牌的数据资源是否仍然可加载？
9. CardView/AimPreview 是否保持 2D UI 独立？
10. 是否把“瞬发牌”和“速攻牌”混为一谈？

如果第 10 条答案是“是”，停止并重新阅读第 2 节。

---

# 12. Codex 当前立即执行的任务

**只执行 Milestone 2.5D-01。**

不要继续做 2.5D-02，也不要顺手重构 CardCommand。

任务：

1. 从当前代码创建/使用 `feature/2-5d-migration` 分支。
2. 保留现有 `scenes/battlefield.tscn`。
3. 新建平行 `scenes/battlefield_25d.tscn`。
4. 创建灰盒地面。
5. 创建 Player3D / Enemy3D 胶囊体。
6. 创建固定斜俯视 Camera3D。
7. 实现鼠标射线到地面。
8. 用 TargetMarker3D 显示鼠标世界落点。
9. 确认新场景独立可运行。
10. 提交：`feat: add parallel 2.5D graybox battlefield`
11. 停止并报告：改了哪些文件、节点树、鼠标射线实现方式、是否存在警告/错误、下一步建议，但不要自动继续。

---

## 最终原则

这不是“把一个 2D 小游戏改成 3D”这么简单。

我们要逐渐建立：

```text
内容数据
CardData / CharacterData / StatusData
         ↓
玩家或 AI 的意图
CardCommand
         ↓
行动拍 / ResponseWindow
         ↓
CardEffectResolver / EffectGraph
         ↓
Combatant3D
         ↓
BattleManager
```

未来编辑器只是把这套底层能力以可视化方式暴露给玩家。

因此当前每一次重构都要问：

> “这个机制以后能不能由数据或编辑器定义，而不是必须在 Player.gd 里手写一个技能？”

如果答案是否定的，优先重构边界，而不是继续堆技能。
