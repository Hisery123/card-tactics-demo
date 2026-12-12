# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-13（forest_v1 十个角色模型的绑定、动画与接入，v0.8.0）
> 资产来源、许可证与精修建议见根目录 `ASSET_REGISTRY.md`。
> **正式仓库：`Hisery123/card-tactics-demo`。** 旧仓库 `card-tactics-prototype` 只作历史来源，不再修改。

## 最终目标

把卡牌战棋原型做成具有完整 UI、地图、模型、动画、特效和完整流程的可玩商业独立游戏 Demo，
全程在云端 Linux 环境开发，不依赖本地电脑。视觉效果由用户最终验收。

**规则约束**：保留当前代码中的游戏规则、战斗机制和数据驱动架构（Card / Terrain / World Resource）。
`CODEX_DEVELOPMENT.md` 是旧文档，**不要**依据它恢复或修改当前的行动拍机制；以现有代码行为为准。

## 云端环境

| 用途 | 命令 |
| --- | --- |
| 安装工具链（幂等） | `bash tools/cloud/setup_env.sh` |
| 全流程验证（应 20 步全过） | `bash tools/cloud/verify_env.sh --with-export` |
| 重建 forest_v1 十个角色（绑定、蒙皮、动作） | `blender --background --python tools/blender/characters/build_forest_characters.py [-- 名字…]` 后 `godot --headless --import` |
| forest_v1 角色无头检查（255 项） | `godot --headless --script res://tools/characters/check_forest_characters.gd` |
| forest_v1 姿势图 / 动作展示视频 / 实战截图 | `tools/characters/forest_pose_sheet.sh`、`record_forest_showcase.sh`、`screenshot_forest_battle.sh`，参数均为输出目录 |
| 职业 / 敌人战斗测试（四组，约 3 分钟） | `bash tools/combat/run_combat_tests.sh` |
| 森林试炼入口 UI 流程检查（无头） | `godot --headless --script res://tools/combat/check_trial_flow.gd` |
| 修改职业 / 敌人数值后重新生成资源 | 编辑 `data/combat/forest_v01.json` → `bash tools/combat/build_combat_data.sh` |
| 森林试炼截图（职业选择、瞄准、预警、结算） | `bash tools/combat/screenshot_trial.sh <输出目录>` |
| 导入资源 | `godot --headless --import` |
| 无头运行游戏 / 场景 | `godot --headless --quit-after 120 [res://场景.tscn]` |
| 截取真实画面（软件渲染） | `bash tools/cloud/screenshot.sh res://场景.tscn 输出.png [帧数]` |
| 运行 Blender 脚本 | `blender --background --python <脚本> -- <参数>` |
| 打包 | `bash tools/cloud/export_game.sh [linux\|windows\|all] [release\|debug]` → `build/` |
| UI 全流程截图（主要界面 9 张） | `bash tools/cloud/screenshot_ui_flow.sh <输出目录>` |
| UI 流程自动检查（无头） | `godot --headless --script res://tools/cloud/check_ui_flow.gd` |
| VFX 回归测试（新仓库自带） | `godot --headless --script res://tools/vfx_regression.gd` |
| 重新生成全部音频 | `~/.local/share/card-tactics-tools/blender-venv/bin/python tools/audio/generate_audio.py` |
| 角色动画检查（无头，27 项） | `godot --headless --script res://tools/cloud/check_character_animation.gd` |
| 重新绑定敌人并生成全部角色动作 | `blender --background --python tools/blender/characters/build_character_animations.py` |
| 重新生成角色装备（12 件） | `blender --background --python tools/blender/characters/build_character_gear.py` |
| 新 GLB 首次导入后启用顶点色导入脚本 | `bash tools/art/set_kit_import_script.sh` 后再 `godot --headless --import` |
| 重拍头像 | `xvfb-run -a godot --rendering-driver opengl3 --resolution 512x512 --script res://tools/ui/render_portrait.gd -- <变体场景> <输出.png> 0` |
| 录制角色动画展示（MP4 + GIF） | `bash tools/cloud/record_character_showcase.sh <输出目录>` |
| 重新生成环境模型（45 个） | `blender --background --python tools/blender/environment/build_environment_kit.py` |
| 重新生成模型封装场景与道具定义 | `godot --headless --import` 后 `godot --headless --script res://tools/world/build_kit_scenes.gd` |
| 重新生成地表贴图 | `~/.local/share/card-tactics-tools/blender-venv/bin/python tools/art/generate_terrain_textures.py` |
| 重新生成两张地图的地形与装饰数据 | `python3 tools/world/build_world_maps.py` |
| 重新生成图标 | `python3 tools/ui/generate_icons.py` 后 `godot --headless --import` |
| 重新渲染角色头像 | 见 `tools/ui/render_portrait.gd` 文件头 |
| 重新生成 UI 主题 | `godot --headless --script res://tools/ui/build_fantasy_theme.gd` |

- Godot 4.7-stable；Blender 5.2.5（`bpy` 模块 + `tools/cloud/blender_cli.py`，仅后台模式）。
- 验证细节与限制见 `docs/CLOUD_ENV_VERIFICATION.md`。

## forest_v1 角色模型接入（本阶段，v0.8.0）

> 细节、扩展方法与已知不足见 `docs/FOREST_CHARACTER_PIPELINE.md`。截图在 `docs/screenshots/forest_characters/`。

- 十个静态模型（用户提供）原样存放在 `art/characters/forest_v1/source/`；`build_forest_characters.py` 把它们焊接修复、绑定骨骼、蒙皮并写入动作，输出到 `art/characters/forest_v1/*.glb`。
- 七个人形共用一套骨骼与姿势表（骨骼名与项目原有角色一致，多两根手持物骨头）；野狼和狼王共用四足骨骼；树妖是四足下身加人形上身，两套姿势表都复用。
- 每个角色有 Idle、Walk、Run、Attack、Cast、Hit、Death，另有特色动作：PowerShot、Volley、Charge、Guard、Place、Toll、Sweep、Chop、Throw、Pounce、Rend、Root。
- 44 张能力牌各自指定了施放动作（数据表 `params.animation`，纯表现）。位移类牌不再打断跑步动画。
- 试炼里的五职业、五敌人全部换成新模型和新头像；上一阶段的方块占位模型与脚本已删除。原有流程（旧的两名英雄与三种旧敌人）没有改动。
- `CharacterVisual3D` 新增 `play_action(动作名)` 与 `fill_light`（背光补亮）。战斗机制、数值、技能逻辑未改。

验证结果（2026-12-13，云端实际运行）：角色无头检查 255 项通过；战斗测试四组 413 项断言通过（与换模型前相同）；试炼与旧流程的 UI 流程检查 0 失败；`verify_env.sh --with-export` 20 / 20 通过。
画面只在软件渲染下检查过（姿势图、三组实战截图、23 秒动作展示视频），没有在真实显卡和真人操作下验收。

## 职业与森林敌人系统（v0.7.0）

> 详细的结构说明、扩展步骤与实现取舍见 `docs/COMBAT_ABILITY_SYSTEM.md`。
> 设计依据：`docs/Forest-Implementation-01.md`（任务书）、`docs/Forest-Encounters-01.md`、`docs/Tactics-Roster-01.md`、`docs/Forest-Balance-v01.xlsx`。

### 怎么进入试玩

主菜单 →「森林试炼」→ 选择单人或双人、每位英雄的职业（可重复）、敌人遭遇 →「开始战斗」。
战斗中顶部有「重新开始」「更换阵容」；胜负界面点「继续」回到职业选择，阵容会被记住。
无头或脚本直接进入：先设 `ForestTrialConfig.hero_ids` / `encounter_id`，再切到 `res://scenes/combat/forest_trial_battle.tscn`。
原有流程（开始游戏 → 荒野 → 矿洞 → 结局）不变，仍使用旧的两名英雄与三种旧敌人。

### 已实现内容

**五个职业**（每人：基础移动 + 普通攻击 + 6 张专属牌，开局全部可用）

| 职业 | 生命 / 普攻 / 射程 / 移动 / 速度 | 资源与场地物 | 专属牌 |
| --- | --- | --- | --- |
| 织网游侠 | 62 / 6 / 500 / 260 / 250 | 钉（最多 2，存至下轮末）、线头（上限 2） | 蛛网术、穿心箭、操丝术、防护之网、收网、共织魔网 |
| 海潮游侠 | 58 / 6 / 500 / 260 / 255 | 潮力 1/1，每轮首次专属射击命中回 1 | 水上行走、潮汐箭、迅捷步、雨幕齐射、逆流箭、回旋射击 |
| 魔契弩手 | 60 / 6 / 525 / 260 / 245 | 魔能初始 2、上限 3；齐射后停供一轮 | 魔能爆、魔契飞矢、魔能齐射、远距魔咒、反应护盾、分裂射击 |
| 幽域追猎者 | 58 / 6 / 450 / 260 / 255 | 退标（存至下轮末）、本拍切向 | 迷踪步、伏击突袭、暗影归途、狡诈动作·撤离、暗袭箭、回影箭 |
| 丧钟审判官 | 60 / 6 / 550 / 260 / 245 | 钟带 5 × 2 米（存至下轮末） | 守卫刻文、丧钟、圣域迁移、粉碎音波、沉默术、亡者低语 |

**五个森林敌人**（同级，无首领 / 精英机制；14 个主动技能 + 5 个被动，各有独立 AI）

| 敌人 | 生命 / 普攻 / 射程 / 移动 / 速度 | 被动 | 主动 | AI 要点 |
| --- | --- | --- | --- | --- |
| 野狼 | 18 / 3 / 130 / 280 / 270 | 撕咬（普攻流血） | 飞扑、疾奔 | 咬完疾奔脱离；够得着就扑，否则疾奔后扑；与狼群从两侧包夹同一目标 |
| 狼王 | 36 / 5 / 175 / 270 / 260 | 野性之心（光环回复、加速） | 召唤狼群、撕裂、狩猎疾奔 | 先召唤并指定集火目标；狩猎疾奔切入撕裂 |
| 强盗劫掠者 | 42 / 5 / 175 / 250 / 245 | 残忍（三式最佳区流血） | 劫掠三式、捕猎绳索、冲锋 | 按三式当前段选站位；弓箭手蓄势时用绳索留人 |
| 强盗弓箭手 | 30 / 4 / 525 / 250 / 245 | 淬毒箭矢（普攻中毒） | 暗箭、捕兽夹、逃脱 | 远处蓄暗箭并在来路放夹；扇区对准队友的绳圈目标；被贴近时逃脱 |
| 树妖 | 32 / 4 / 475 / 250 / 245 | 自然亲和（树苗在旁回复） | 穿刺之矛、投掷树苗、纠缠根须 | 树苗守一侧、长矛打另一侧；有追击者配合或被贴近时用根须 |

敌人 AI 只读公开战场信息（位置、生命、可见场地物与状态）和队友在本轮公告的意图（`AbilitySystem.ai_notes`），不接触玩家的规划控制器；`test_rules.gd` 有一条静态检查守住这一点。

**遭遇预设**（`resources/combat/encounters/`）：五种单体、狼群（狼王 + 2 狼）、双强盗、树妖与追击者（树妖 + 2 狼）、森林混编（劫掠者 + 弓箭手 + 树妖）。

**战斗界面新增**：八张手牌自动压缩排布（悬停恢复原大小）；能力牌的范围预览（瞄准时蓝色、已规划的牌金色）；两步瞄准（守卫刻文、回旋射击、分裂射击）；无需瞄准的牌点击即入槽；卡面角标显示休整轮数或职业提示（「需退标」「停供」「竖劈」）；不可用时给出原因；单位头顶与面板显示资源和状态（线头、潮力、魔能、流血、中毒、保护、下一式、暗箭蓄势）；场地物带文字（绳圈拉回倒计时、捕兽夹 / 树苗是否激活、钉剩余轮数、钟带、暗箭公开扇区）。

### 测试结果（2026-12-12，云端无头环境实际运行）

| 测试 | 内容 | 结果 |
| --- | --- | --- |
| `test_class_cards.gd` | 30 张职业牌逐张真实执行；钉线续期与过期、先移后射、满格齐射与停供、伏击角度 / 距离边界、丧钟只响一次 | 122 项断言全部通过 |
| `test_enemy_skills.gd` | 14 个主动 + 5 个被动；召唤次轮行动、重叠光环、三式轮换与最佳区、绳圈出入、暗箭取消、陷阱延时、树苗恢复中止 | 109 项断言全部通过 |
| `test_rules.gd` | 双普通牌拒绝、双瞬发、出手顺序、首牌被跳过、落空仍休整、执行时资源不足、拍末统一结算、跨战斗清理、同职业双人互不共享、AI 不读玩家计划 | 76 项断言全部通过 |
| `test_duels.gd` | 25 组职业 × 敌人单挑、4 个编组（双人队与单人各一次）、同职业双人、重开 | 34 场全部打出胜负，无卡死，106 项断言通过 |
| `check_trial_flow.gd` | 主菜单 → 试炼 → 选阵容 → 真实 UI 规划（无目标 / 单步 / 两步 / 撤回 / 拒绝 / 换人）→ 结算 → 重开 → 结果 → 返回 | 0 失败 |
| `verify_env.sh --with-export` | 原有 15 步（含旧流程 UI、角色动画、VFX 回归、Linux / Windows 导出）+ 新增 4 步 | 19 / 19 通过 |

没有做的验证：真人操作手感、真实 GPU 下的画面与帧率、Windows 实机运行（只验证了导出成功与 Linux 包可启动）。
截图见 `docs/screenshots/forest_trial/`（软件渲染）。

### 保持不变的规则

同步行动拍：每单位每轮最多 2 张牌、最多 1 张普通牌、允许双瞬发；弹道真实飞行与碰撞、移动可躲避、技能可落空；各单位指令链同时开始、链内顺序执行；伤害拍末统一结算，之后才回复。没有改成传统回合制。
旧的六张牌与旧敌人 AI 的行为没有变化（`AbilitySystem` 不在场时所有新钩子都跳过）。

### 对既有代码的改动（都为接入新系统，范围尽量小）

- `Player25D` / `Enemy25D` 原本是两份几乎相同的脚本，现合并到 `scripts/combat/combat_unit_3d.gd`（`CombatUnit3D`），两者只保留队伍默认值。新增：按定义套用面板、指定速度的移动、中途停止 / 削减剩余移动、本拍定身、与减速分开计算的加速倍率、治疗。
- `CardData`：新增效果类型 `ABILITY`、`cooldown_rounds`、`ability_params`。
- `CardEffectResolver3D`：能力牌交给 `AbilitySystem`；每条指令开始时通知一次（丧钟监听）；跳过控制可被免疫。
- `BattleManager25D`：回合 / 拍钩子、等待延迟事件、伤害统一经过减伤入口、运行中加入单位（召唤）。
- `PlanningController3D`：接入能力规则的拒绝原因；`add_prepared_command`；位移类能力牌参与起点预测。
- `Projectile3D`：可贯穿、可在飞过某距离后变为贯穿。
- `BattleUI25D`、`HandManager`、`CardView`、`TargetingController3D`、`PredictionGhostManager3D`、状态显示与表现监听器：见上方「战斗界面新增」。
- 主菜单增加「森林试炼」按钮。

### 数值假设

- 全部取自 V0.1 表；1 米 = 100 卡牌单位；一拍按 1.0 秒计算设计延迟（丧钟 0.2 拍、粉碎音波 0.15 拍）。
- 玩家方专属弹道未给速度，统一用 1400 卡牌单位/秒、默认宽 60。
- 近战范围技能的前摇为 0.3 拍、雨幕齐射 0.25 拍（设计表未给，为了让移动可以躲开而设，可在数据表调）。
- 保护（防护之网）存至下轮末；捕兽夹 / 树苗放置后存 3 轮（含放置当轮之后的 3 轮）。
- 试炼战场出生点：英雄 (-5, ±2)，敌人从 (5, 0) 起排开，初始间距约 5 米。

## 角色模型与动画系统

### 角色

五个单位共用两个基础模型，通过“装备方案”区分（详见 `ASSET_REGISTRY.md` 的角色一览）：

- 英雄：艾琳（短剑 + 鲁特琴）、罗文（法师帽 + 蓝斗篷 + 发光法杖、偏冷色调）。
- 敌人：裂牙掠夺者（绿色、放大、战斧 + 尖刺肩甲）、灰羽射手（浅灰、缩小、弓 + 箭袋 + 披风）、织网术士（紫色、蛛网法杖 + 披肩）。
- 原有的高质量模型文件没有被覆盖：敌人的绑定版本是新文件 `enemy_rigged_v01.glb`，bard 的新动作在单独的 `bard_animations_v01.glb` 里。

### 动画

| 状态 | Bard | 敌人 | 触发 |
| --- | --- | --- | --- |
| Idle | 原有 | 新生成 | 不移动时 |
| Run | 新生成 | 新生成 | 正常移动 |
| Walk | 原有 | 新生成 | 移动且被减速（`current_move_speed_multiplier < 1`） |
| Attack | 新生成 | 新生成 | 普通攻击触发（resolver 的 `attack` 阶段） |
| Cast | 新生成 | 新生成 | 技能施放（`cast`、`blink_out` 阶段） |
| Hit | 新生成 | 新生成 | 生命值减少且未死亡 |
| Death | 新生成 | 新生成 | `died` 信号；播放一次并停在最后一帧 |

Attack / Cast / Hit 播完后自动回到 Idle / Run / Walk。

### 结构（逻辑与表现分离）

- `scripts/visuals/character_visual_3d.gd`（`CharacterVisual3D`）：通用角色表现。只读取父节点已有的 `is_moving`、`velocity`、
  `current_move_speed_multiplier`，负责动画状态、朝向、材质和装备。任何带同名动画的模型都能用；缺少的状态会被跳过。
  `BardVisual3D` 与敌人脚本现在只是它的空子类（保留旧引用）。
- `scripts/visuals/combat_animation_director.gd`（`CombatAnimationDirector`，挂在 `battlefield_25d.tscn`）：只**监听**
  resolver 的表现阶段和单位的生命 / 死亡信号，再调用角色表现的 `play_attack()` 等方法；不向战斗逻辑回传任何东西。
  战斗判定、移动速度、伤害、结算时序都没有改（自动检查里有“移动速度未变”“伤害数值未变”两项）。
- 死亡：战斗逻辑会把死亡单位设为不可见，所以导演把它的视觉节点移到战场根节点下，让倒地动画和尸体保持可见。
- `CharacterLoadout` / `CharacterAttachment`（`scripts/visuals/`）：色调、体型缩放、骨骼挂点装备。
- 动画定义在 `build_character_animations.py` 的 `POSES` 里，用角色空间的关键姿势描述，同一套定义可驱动任何使用这套骨骼命名的骨架。
- 替换方法：换模型 → 改变体场景里的模型引用；换某个动作 → 在 Blender 里导出同名动作；换装备 → 改装备方案资源。
- 探索与战斗使用同一批变体场景；探索中的跟随者是罗文。
- 展示场景：`scenes/characters/character_showcase.tscn`（五个单位循环播放全部状态）。

## 地图与环境美术

### 两张地图

- **迷雾荒野** `scenes/world/world_vertical_slice.tscn`（88m × 128m 山谷）：南端商人营地（补给摊、帐篷、篝火、传送石）→ 林间石板路 →
  西侧岔路的宝箱空地 → 中部森林战斗空地（原地遭遇战）→ 东侧矿石采集场（3 处矿脉）→ 北端矿场与废弃矿洞入口（传送石）。
- **废弃矿洞** `scenes/world/dungeons/test_mine_dungeon.tscn`：入口矿道（铁轨、支架）→ 水晶洞窟（原地遭遇战）→ 西侧宝箱凹室 → 石柱地牢大厅 → 返回地面的出口。
  矿洞遭遇战由“切换到棋盘格战场”改为与荒野相同的原地战斗。

两张地图都沿用三层结构：`TerrainLayer`（Surface + Edges）、`DecorationLayer`（Props + GroundCover）、`GameplayLayer`（出生点、可交互物、遭遇战、敌人）。
地形与道具在运行时由现有的 `TerrainMapBuilder` / `TerrainEdgeBuilder` / `TerrainPropBuilder` 生成。

### 生产管线（全部无外部输入、无本地路径）

| 内容 | 来源 | 产物 |
| --- | --- | --- |
| 45 个模块模型（树、营地、宝箱、矿脉、矿洞入口、水晶、石柱等） | `tools/blender/environment/build_environment_kit.py` | `art/environments/kit/models/**.glb` + `kit_manifest.json` |
| 封装场景（碰撞代理、灯光、光晕）与 `TerrainPropDefinition` | `tools/world/build_kit_scenes.gd` | `scenes/environment/kit/**`、`resources/environment/kit/**` |
| 9 套可平铺地表贴图（basecolor / normal / roughness） | `tools/art/generate_terrain_textures.py` | `art/environments/terrain_textures/` |
| 地图地形数据与装饰摆放 | `tools/world/build_world_maps.py` | `resources/world/maps/*_terrain.tres`、`*_props.tres`、`*_layout.txt` |

- 模型颜色存在顶点色里；`tools/world/kit_post_import.gd` 是这些 GLB 的导入脚本，负责让材质读取顶点色。
- 地表材质集：`resources/terrain/materials/forest/`（草 G、泥 D、石板路 P、石地 S）与 `cave/`（泥 D、石 S、路 P、岩体 G）。
- 崖壁：`resources/terrain/edges/forest_cliff_edge_profile.tres`、`cave_cliff_edge_profile.tres`。
- 草丛：`GroundCoverBuilder`（MultiMesh，纯视觉）。光晕：`shaders/environment/light_pool.gdshader`，强度由场景里的 `SceneLighting` 控制（白天弱、地下强）。
- 改地图：编辑 `build_world_maps.py` 里的空地 / 道路 / 手摆道具后重新运行；可交互物位置在场景里手摆，脚本会打印各标记点的世界坐标供对照。
  这是 Demo 阶段的快速方案；正式生产应改为编辑器内的刷子直接编辑同样的两个资源。

### 复用与替换

- 复用：现有灌木 A/B、岩石 A/B、bard 模型、敌人模型、VFX 系统、战斗会话 `battlefield_25d.tscn`。
- 探索队伍：`PartyAvatar3D` 换成 bard 模型并带行走动画，另加一个纯视觉的跟随者 `PartyFollower3D`；探索中的敌人换成正式敌人模型，与战斗中一致。
- 可交互物元素场景（`scenes/world/elements/`）全部换成正式外观；宝箱和矿脉有“可用 / 已用”两套外观（`Interactable3D` 的 `AvailableVisual` / `UsedVisual`）。
- **现有两棵“树”不是树**：`env_forest_tree_a/b_lod0.glb` 里是一堆小球（提取错了网格）。其封装场景已改为引用新生成的松树，原 GLB 保留未动。
- 岩石 B 的模型原点偏移，已在封装场景里归中。
- `forest_battlefield_20x20.tscn` 改用新的森林地表材质集。

### 其他改动

- 修复首次导入的字体报错：主题不再用 `gui/theme/custom` 项目设置，改由自动加载 `UIBootstrap` 在运行时应用（全新导入 0 条错误）。
- `TerrainPropPlacement` 新增 `yaw_degrees`（任意角度旋转，向后兼容）。
- `rendering/limits/opengl/max_lights_per_object` 提高到 16（矿洞里灯光较多）。
- `check_ui_flow.gd` 增加了两张地图的地形、道具生成和矿洞遭遇战的检查。

## 仓库迁移与整合

- 基础：新仓库 `main`（2cd2767c，本地完整版本：敌人模型、森林环境资产、VFX 系统、地形改进、卡牌表现字段）。
- 来源：旧仓库 `claude/battle-ui-card-art`（bc7e9a27，含 PR #4 云端环境、#5 主菜单与设置、#6 战斗/探索 UI 与卡牌美术）。
- 方式：以共同祖先 af9e980 做 `git merge`，保留双方历史，没有手工重做任何功能。

**冲突处理（只有 2 个文件真正冲突，均采用新仓库版本）**

| 文件 | 处理 |
| --- | --- |
| `scripts/terrain/terrain_edge_builder.gd` | 双方修了同一个解析错误，取新仓库写法 |
| `resources/terrain/materials/terrain_material_set_prototype.tres` | 双方修了同一个数组类型问题，取新仓库的 `Array[Resource]`（与新仓库脚本一致） |

**自动合并后逐项核对的文件**

- 六张卡牌 `.tres`：新仓库的 VFX 字段与旧仓库的图标、描述并存。已用脚本逐属性对比合并结果与新仓库基准，
  除 `icon`、`description` 外 **0 处差异**（数值、弹道、目标策略、VFX 均未变）。
- `scenes/battlefield_25d.tscn`：保留新仓库的敌人模型 `VisualRoot` 与 `VFXManager`，加入旧仓库的单位显示名、头像与暂停菜单。
- `scripts/targeting_controller_3d.gd`：保留新仓库的瞄准可视化，加入「Esc 仅在瞄准时被吞掉」。
- `scripts/ui/unit_health_bar_3d.gd`：保留新仓库的血条缓动，加入主题配色。
- 地形脚本：全部为新仓库版本；旧仓库只贡献了 `forest_tree_prototype.tscn` 的 `ConeMesh` 修复。

**兼容性修复（唯一一处）**

- 新仓库的 `BattleVFXManager` 已有世界空间伤害/治疗数字，因此去掉了 `BattleFeedbackLayer` 里重复的伤害飘字，
  只保留「击倒」、状态（束缚/减速）飘字和回合提示。

**验证**

- `verify_env.sh --with-export` 14 步全过，其中包括新仓库自带的 `tools/vfx_regression.gd`（18 项全过，与合并前基准一致）。
- 软件渲染截图确认：主菜单、探索 HUD、原地战斗（敌人模型正常显示）、森林战场（地面、道具、UI 均正常）。

## 当前游戏流程（完整 Demo，预计 10–20 分钟）

1. **主菜单** →「开始游戏」（重置进度）。
2. **商人营地**（迷雾荒野南端）：弹出探索指引；左侧显示主线目标。激活营地传送石，可在补给摊购物。
3. **林间道路**：西侧岔路有宝箱，继续向北进入森林空地 → **第一场遭遇战**（首次战斗弹出战斗指引）。
4. 东侧岔路是**矿石采集场**（3 处矿脉）。
5. 继续向北 → 矿场前的空地 → **第二场遭遇战**（矿场守卫）。
6. **矿场**：传送石、废弃矿洞入口。
7. **废弃矿洞**：入口矿道（1 处矿脉）→ 水晶洞窟 → **最终战斗** → 西侧凹室宝箱、洞窟矿脉 → 地牢大厅。
8. 击败洞窟敌人后，北端出口变为「完成试玩」→ **通关界面**（用时、金币、矿石、宝箱与矿脉收集数）→ 重新开始 / 返回主菜单 / 退出。

任何游戏场景按 Esc 打开暂停菜单：继续 / 设置 / 重新开始 / 返回主菜单 / 退出。战斗失败后遭遇战重置，可再次挑战。

### 流程相关的结构

- 主线目标：`resources/world/flow/demo_objectives.tres`（`DemoObjectiveList` / `DemoObjective`），每个目标只读取 `WorldState` 里已有的进度集合，
  改流程只需改这张表。HUD 上的 `ObjectiveTracker` 负责显示。
- 新手提示：`scenes/ui/tutorial_hint.tscn`（`TutorialHint`），每局只显示一次，记录在 `WorldState.story_flags`。
- `WorldState` 新增 `story_flags`（提示已读、到访区域、通关）和 `play_time_seconds`。
- 通关：`DungeonExit3D` 的 `completion_encounter_id` / `completion_scene`；通关界面 `scenes/ui/menu/demo_complete.tscn`。
- 三场战斗使用同样的三名敌人和同样的数值；最终战斗没有单独加强（未改动战斗数值）。
- `WorldCombatController` 现在每场战斗后都重建战斗会话（此前只在失败后重建），因此同一张地图可以有多场遭遇战；
  **效果是每场战斗开始时英雄满血**，这与失败重来、跨场景进入时原本的表现一致。

## 音频系统

- 自动加载 `AudioManager`（`scripts/audio/audio_manager.gd`）：音乐与环境音各一条循环轨并带淡入淡出，音效用播放器池；
  所有按钮自动带点击音，卡牌自动带选择音。
- 总线：Music、SFX、Ambience（并入 SFX），定义在 `default_bus_layout.tres`；设置里有主音量、音乐音量、音效音量。
- `SceneAudio`（各场景里的节点）决定该场景的音乐与环境音，并在进入 / 离开战斗时切换战斗音乐。
- `CombatAudioDirector`（挂在 `battlefield_25d.tscn`）只监听战斗已有的信号播放攻击、射击、施法、命中、受击、死亡、胜负音效。
- 交互音效：`Interactable3D.interact_sfx`，由队伍到达并互动时播放。
- 全部音频由脚本合成，见 `ASSET_REGISTRY.md` 第 4 节。

## 体验优化

- **树木遮挡**：`OcclusionFader` 把挡在镜头与队伍之间的高大道具（树、岩石、帐篷、水晶等）变为半透明。
- **移动**：队伍直线移动、没有寻路。新增卡住检测（被障碍挡住约 0.5 秒后停下，不再原地奔跑）；被挡在远处时不会隔空互动。
- **战斗空地**：两处森林遭遇战和矿洞遭遇战的场地内不摆放装饰道具，保证视野、技能范围与移动路径清晰。

## UI 架构（后续 UI 均应沿用）

- **主题**：`resources/ui/fantasy_theme.tres` 是项目默认主题（`project.godot` 的 `gui/theme/custom`），
  由 `tools/ui/build_fantasy_theme.gd` 生成。改配色/字号时改脚本并重新生成，不要在各场景写零散 override。
  变体：`TitleLabel` `HeaderLabel` `BannerLabel` `AnnounceLabel` `SmallLabel` `TinyLabel` `HintLabel`、
  `MainMenuButton` `PrimaryButton`、`HudPlate` `HudPlateSelected` `HudPill`。
  代码里要用颜色时取 `UIPalette`（`scripts/ui/ui_palette.gd`）。
- **字体**：Cinzel + Noto Serif SC（SIL OFL），在 `art/ui/fonts/`。
- **图标**：`art/ui/icons/*.svg`，白色单色字形，由 `tools/ui/generate_icons.py` 生成，UI 用 `modulate` 着色。
- **头像**：`art/ui/portraits/bard.png` 是用软件渲染从 bard 模型拍的；`Player25D` / `Enemy25D` 新增了
  仅供展示的 `portrait` 导出属性，在 `battlefield_25d.tscn` 里赋值。
- **设置**：自动加载 `GameSettings`。

### 卡牌模板

- `scenes/ui/card_view.tscn` + `scripts/card_view.gd`：唯一的卡面模板，所有显示内容来自 `CardData`。
- `resources/ui/cards/card_style_set.tres`（`CardStyleSet` / `CardFrameStyle`）：按卡牌数据自动归类为
  移动 / 位移 / 攻击 / 射击 / 范围 / 控制 / 防御 / 治疗 / 技能，决定边框色、插画底色和默认图标。
  归类规则在 `CardStyleSet.get_archetype_id()`。
- **新增卡牌**：只需新建 `cards/xxx.tres` 并（可选）指定 `icon`；边框、类别、行动时机徽记（主/瞬/速）、
  数值标签（伤害、射程、移动、减速、束缚等）全部自动生成，不需要改 UI。
- 手牌平时半藏在屏幕下沿，悬停升起放大、选中微升并发光；放入行动槽后变为只含名称和插画的紧凑卡面。

### 战斗 UI

- `scenes/ui/battle_ui_25d.tscn` + `scripts/battle_ui_25d.gd`：上方阶段牌与提示、右上敌方面板、左下行动槽、
  底部手牌、右下结算按钮。逻辑调用与之前一致，只改了表现层。
- `scripts/ui/battle/`：`enemy_intent_entry`（敌人血量、状态、已规划的卡牌图标；敌人在结算开始时才规划，
  之前显示「？」）、`battle_feedback_layer`（伤害飘字、状态飘字、屏幕中央回合提示）、
  `battle_result_overlay`（胜利 / 败北 / 两败俱伤）、`unit_status_row` 与 `combatant_status`（只读轮询
  单位现有的 `skip_next_command_count`、`current_move_speed_multiplier` 显示束缚 / 减速）。
- 战斗结束后 `BattleUI25D` 发出 `result_acknowledged`，`WorldCombatController` 与 `BattleReturnAdapter25D`
  等玩家点「继续」后才返回探索。
- `scenes/ui/party_frames.tscn`：队伍头像框，战斗和探索共用。

### 探索 UI

- `scenes/ui/world/world_hud.tscn` + `scripts/ui/world/world_hud.gd`（`WorldHUD`）：区域名、资源栏、交互提示、
  飘窗提示、商店与传送面板。两个世界场景都实例化它；`WorldScene3D` 只调用它的方法和信号。
- `scenes/ui/menu/pause_menu.tscn`：暂停菜单，放在游戏场景的第一个子节点，让玩法节点先处理 Esc。

## 已完成

- 云端工具链、验证、打包、截图脚本；`export_presets.cfg`（Linux、Windows）。
- 奇幻风格主菜单、设置面板、正式主场景。
- 六张卡牌的完整卡面与可复用卡牌模板、图标集。
- 完整战斗 UI、探索 HUD、商店 / 传送面板、暂停菜单、伤害飘字、状态与回合提示、胜负界面。
- UI 全流程自动检查（`check_ui_flow.gd`，已并入 `verify_env.sh`）。
- 首批五职业（30 张专属牌）、五森林敌人（14 主动 + 5 被动 + AI）、森林试炼入口与配套无头测试（v0.7.0）。
- forest_v1 十个角色的骨骼绑定、蒙皮、基础与特色动作、游戏内接入（v0.8.0）。

## 本阶段对既有内容的改动（均不涉及规则）

- 单位显示名由占位英文改为：艾琳、罗文、裂牙掠夺者、灰羽射手、织网术士；区域名改为迷雾荒野、废弃矿洞。**均为占位，可随时改。**
- `basic_move`、`flash`、`cocoon` 三张卡的描述文字润色（去掉「像素」「Command」等开发用语），数值与效果未变；六张卡都指定了图标。
- `TargetingController3D`：Esc 只在正在瞄准时才被吞掉，否则继续传给暂停菜单。
- `WorldState.reset()`：新方法，开始新游戏时调用。
- 战斗结束后不再立即切回探索，而是先显示结算界面。

## 已知问题与待定事项（供人工试玩时重点检查）

**职业与森林敌人（v0.7.0）**

1. **平衡未经人工试玩**：自动对战只验证“能打完、不卡死”，胜负由一个很简单的测试用英雄脚本打出，不代表平衡。V0.1 数值下单体敌人普遍偏弱（多数 2–5 轮结束），狼王与编组遭遇明显更难。
2. **操作手感未经真人验证**：两步瞄准、选钉 / 选友军（取离光标最近的一个）、八张手牌的压缩排布只在软件渲染截图与无头流程里检查过。
3. **表现仍有占位**：十个角色已换成 forest_v1 模型与程序关键帧动作（生硬处见 `docs/FOREST_CHARACTER_PIPELINE.md` 第 9 节）；专属牌按类型复用现有 8 个图标；弹道只有箭与魔法弹两种外观；场地物与预警是地面色块加文字；没有新增音效。
4. **沉默术**：按原稿实现为免一次“跳过行动”控制，森林五敌没有这种控制（设计文档同样标注未定案），实战中暂时无用。
5. **敌人不预判移动**：弹道与范围技能瞄准目标当前位置，横向移动较容易躲开；暗箭靠扇区和绳圈配合弥补。
6. **敌人意图**：沿用原规则，结算开始才决定并显示；规划阶段只能看到公开的预警（扇区、三式当前段、绳圈、陷阱、树苗）。
7. **未做的范围**：联机、世界首领、装备成长、盾牌减伤（任务书要求首轮关闭）、狼王“无限制召唤”对照组、职业专属牌的抽牌 / 解锁（当前开局全部可用）。
8. 试炼只在森林战场一张图上进行，没有接入探索流程；探索流程里的遭遇仍是旧敌人。
9. 无头测试在虚拟渲染器下会打印 `Parameter "material" is null`（受击闪白还原空覆盖材质时触发，真实渲染器下不出现），不影响结果。

**此前遗留**

1. **音频未经人耳验收**：全部是代码合成，只做了数值检查。
2. **旧流程战斗难度未经试玩验证**。
3. **没有寻路**：探索时队伍直线移动，被树或岩石挡住会停下。
4. **性能未实测**：云端没有 GPU 无法测帧率。
5. 动作是脚本关键帧动画，攻击不分职业；敌人蒙皮自动计算；装备是刚体（详见 `ASSET_REGISTRY.md`）。
6. 环境：模型面数偏低、崖壁阶梯状、地表混合有方块感、无水面。
7. 游戏标题、单位名、区域名仍是占位名；没有存档；没有商人 NPC 形象。
8. 资产许可证：bard、敌人、灌木、岩石等“用户提供”的资产来源未核实。
9. 旧 2D 战斗场景未维护。单位头顶血条里的名字很小。
10. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块；`prepare_forest_vertical_slice_assets.py` 依赖本地源模型，云端无法运行。

## 下一阶段任务

1. 在真实 Windows 上从「森林试炼」逐个职业试玩五个单体敌人与四个编组，记录手感、可读性与数值问题。
2. 按试玩结果在 `data/combat/forest_v01.json` 调数值（改完运行生成脚本与 `run_combat_tests.sh`）。
3. 决定沉默术的最终效果；决定是否给敌人加入移动预判。
4. 角色精修：由动画师替换程序动作、手修关节权重、重绘侧面贴图；替换其余占位：专属牌图标、弹道与场地物特效、技能音效。
5. 把森林敌人接入探索流程的遭遇；之后再扩展下一批职业（照 `docs/COMBAT_ABILITY_SYSTEM.md` 第 5 节）。
