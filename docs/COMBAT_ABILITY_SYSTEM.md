# 能力系统与森林首批内容 · 开发说明

本文面向后续接手的开发者（人或 AI），说明五职业、五敌人的实现方式，以及新增一个职业或敌人需要做什么。
设计依据见 `docs/Forest-Implementation-01.md`、`docs/Forest-Encounters-01.md`、`docs/Tactics-Roster-01.md`。

## 1. 总体结构

```
data/combat/forest_v01.json        唯一的数值表（改数值只改这里）
  └─ tools/combat/build_combat_data.sh  生成 ↓
resources/combat/cards/<单位>/*.tres    CardData（effect_type = ABILITY）
resources/combat/units/*.tres           CombatantDefinition（面板、专属牌、被动说明、kit / brain 脚本）
resources/combat/encounters/*.tres      EncounterDefinition（敌人编组）
resources/combat/forest_catalog.tres    CombatCatalog（职业、敌人、遭遇索引）

scripts/combat/
  combat_unit_3d.gd        所有战场单位的共同身体（生命、移动、拍内减速/加速/定身）
  ability_system.gd        共享规则：弹道、突进、范围、持续伤害、保护、冷却、场地物、延迟事件、回合钩子
  unit_kit.gd              规则脚本基类（一张牌 = 一个 cast_<handler> 协程）
  kits/*.gd                十个单位各一个小脚本
  combat_geometry.gd       圆 / 扇形 / 矩形：预览、预警、命中判定、AI 共用
  shape_visual_3d.gd       把上述形状画在地面（占位表现）
  battlefield_object.gd    跨轮场地物（钉、退标、钟带、绳圈、捕兽夹、树苗、暗箭扇区）
  ability_commands.gd      构造 CardCommand（玩家瞄准、敌人 AI、测试共用）
  ability_preview_3d.gd    瞄准与已规划牌的范围预览
  combat_roster.gd         按定义创建单位节点与 AI 节点（试炼阵容、召唤物）
  ai/unit_ai_controller.gd 敌人 AI 节点（校验规划规则）
  ai/unit_brain.gd         决策基类与出牌辅助
  ai/brains/*.gd           五个敌人的决策脚本
  trial/                   森林试炼战斗场景脚本与阵容配置
```

`AbilitySystem` 是可选节点：旧战斗场景（世界流程里的遭遇）没有它，`BattleManager25D` / `CardEffectResolver3D` 的钩子全部跳过，行为与之前一致。

## 2. 没有改变的规则

- 同步行动拍：每个单位每轮最多 2 张牌、最多 1 张普通牌（PRIMARY），允许双瞬发。
- 各单位的指令链同时开始，链内顺序执行；出手点取**执行时**的真实位置。
- 弹道是真实飞行的 `Projectile3D`，命中靠物理重叠；近战范围牌有可配置的前摇（`windup`，单位：拍），前摇结束时才判定，移动可以躲开。
- 所有伤害先进入 `pending_damage`，**拍末统一结算**；之后才处理回复。
- 敌人意图在结算开始时才决定，规划阶段只显示公开信息（暗箭扇区、三式当前段、绳圈、陷阱、树苗）。

## 3. 数值与单位

- 1 米 = 100 卡牌单位 = 2 世界单位，只通过 `CardSpatial3D` 换算。
- 速度为卡牌单位/秒（250 → 5 世界单位/秒）。
- 行动拍没有固定秒数；`AbilitySystem.beat_seconds`（默认 1.0）用于“0.2 拍”这类设计延迟。
- 单位体半径 `AbilitySystem.unit_radius`（27.5 卡牌单位）：伤害范围按“形状 + 体半径”判定；区域归属（钟带内、绳圈内、光环内、陷阱触发、最佳区）按单位中心判定。
- 改数值：编辑 `data/combat/forest_v01.json` → 运行 `tools/combat/build_combat_data.sh`。不要手改 `resources/combat` 下的 `.tres`。

## 4. 一张能力牌的生命周期

1. **规划**：`PlanningController3D.get_planning_rejection_reason` → `AbilitySystem.get_plan_rejection`（休整、同牌一轮一次）→ `kit.plan_rejection`（资源、前置条件）。
2. **瞄准**：`AbilityCommands.stages_of(card)` 给出瞄准步骤（默认一步；`ability_params.aim` 可声明两步，如“先选点再选方向”）。`AbilityPreview3D` 调 `kit.preview_shapes` 画范围。
3. **成牌**：`AbilityCommands.build` 写入瞄准意图；会移动施法者的牌通过 `kit.predict_end` 写入 `extra_data.predicted_end`，供后续牌的起点预测与幽灵显示。
4. **执行**：`CardEffectResolver3D.execute_command` → `AbilitySystem.execute`（开始休整、发出 cast 表现事件）→ `kit.cast_<handler>(command)`。
5. **命中**：kit 调 `hit` / `strike` → `AbilitySystem.deal_damage` → `BattleManager25D` 统一入账；减伤（保护、反应护盾）与命中事件（流血、补格、共织追击）都在 `modify_incoming_damage` 这一处发生。
6. **回合钩子**：`begin_round` / `beat_end_before_damage`（持续伤害）/ `beat_end_after_damage`（回复）/ `end_round`（场地物过期、冷却推进）。

休整规则：`cooldown_rounds = N` 表示使用后接下来 N 个完整轮次不可用；落空也消耗；被跳过的指令不执行、不进休整、不推进三式。

## 5. 新增一个职业或敌人

1. 在 `data/combat/forest_v01.json` 的 `units` 里加一项（面板、`kit`、可选 `brain`、专属牌与参数）。
2. 写 `scripts/combat/kits/<id>_kit.gd`，继承 `UnitKit`：
   - 每张牌一个 `cast_<card_id>(command)`；纯位移牌可直接用 `handler: "move"`，纯直线射击用 `handler: "shot"`。
   - 数值一律从 `card` 字段或 `P(card, "键")` / `KP("键")` 读取。
   - 资源放 `state.resources`，本拍 / 本轮 / 整场标记放 `state.beat_flags` / `round_flags` / `battle_flags`。
   - 需要跨轮的东西用 `sys.spawn_object`，在 `on_round_end` / `on_object_expired` / `on_physics_tick` 里处理。
3. 敌人再写 `scripts/combat/ai/brains/<id>_brain.gd`，继承 `UnitBrain`，重写 `decide()`，用 `use_dir` / `use_point` / `use_none` / `use_attack` / `use_basic_move` 出牌。只能读公开战场信息与 `sys.ai_notes`（队友公告）。
4. 运行生成脚本，再为每张牌在 `tools/combat/test_*.gd` 里补一条固定站位的断言。

不需要改 `AbilitySystem`、战斗管理器或 UI。

## 6. 测试

```bash
tools/combat/run_combat_tests.sh          # 全部四组，约 3 分钟
godot --headless --path . --script res://tools/combat/test_class_cards.gd   # 30 张职业牌
godot --headless --path . --script res://tools/combat/test_enemy_skills.gd  # 14 主动 + 5 被动
godot --headless --path . --script res://tools/combat/test_rules.gd         # 通用规则
godot --headless --path . --script res://tools/combat/test_duels.gd         # 25 组单挑 + 编组 + 双人
```

`tools/combat/combat_sandbox.gd` 是测试沙盒：固定阵容与站位，脚本化双方出牌（敌人用 `script_foe`，英雄用 `brain()` 的出牌辅助），逐轮推进并断言状态。
沙盒把 `Engine.time_scale` 与物理帧率同步放大 10 倍，游戏内每帧仍是 1/60 秒，弹道不会穿透。

## 7. 已知的实现取舍

- 沉默术按原稿实现为“免一次来自钟带内敌人的跳过行动”，森林五敌没有这种控制，测试用旧的蛛茧牌验证；是否改为免禁锢或拉回尚未定案（设计文档同样标注未定）。
- 亡者低语的“目标在钟带内”以出手时的钟带、命中时的目标位置为准（同轮先低语后粉碎仍有加成）。
- 共织魔网的“穿线”按“射击起点到目标的连线与钉线相交”判定，对任何直射（含远程普攻）生效。
- 树苗“未激活”理解为尚未被触发追击；放置当轮不警戒，但已计入自然亲和。
- 狼王光环包含狼王自身；速度加成在每轮开始时按当时位置判定。
- 暗袭、飞斧等敌方弹道按当前目标位置瞄准，不预判移动。
- 表现：十个角色使用 forest_v1 模型（见 `docs/FOREST_CHARACTER_PIPELINE.md`）；每张牌的 `params.animation` 指定施放动作，`UnitKit.animation_for` 可按状态改写（劫掠三式、暗箭蓄势）；专属牌图标按类型复用现有图标；场地物与预警为地面色块加文字。
