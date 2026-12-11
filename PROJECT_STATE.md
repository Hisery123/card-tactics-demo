# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-11（音频、完整流程与体验完善，v0.6.0；第一轮完整化开发结束）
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
| 全流程验证（应 15 步全过） | `bash tools/cloud/verify_env.sh --with-export` |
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

## 角色模型与动画系统（本阶段）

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

## 地图与环境美术（本阶段）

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

## 仓库迁移与整合（本阶段）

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

## 体验优化（本阶段）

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

## 本阶段对既有内容的改动（均不涉及规则）

- 单位显示名由占位英文改为：艾琳、罗文、裂牙掠夺者、灰羽射手、织网术士；区域名改为迷雾荒野、废弃矿洞。**均为占位，可随时改。**
- `basic_move`、`flash`、`cocoon` 三张卡的描述文字润色（去掉「像素」「Command」等开发用语），数值与效果未变；六张卡都指定了图标。
- `TargetingController3D`：Esc 只在正在瞄准时才被吞掉，否则继续传给暂停菜单。
- `WorldState.reset()`：新方法，开始新游戏时调用。
- 战斗结束后不再立即切回探索，而是先显示结算界面。

## 已知问题与待定事项（供人工试玩时重点检查）

1. **音频未经人耳验收**：全部是代码合成，只做了数值检查。音乐性、音量平衡、循环是否自然都需要试听。
2. **战斗难度未经试玩验证**：三场战斗敌人相同，每场英雄满血。是否过难、过易、最终战是否需要加强，需要试玩后决定。
3. **没有寻路**：队伍直线移动，被树或岩石挡住会停下，需要玩家绕行；密林区域内行走会频繁被树干挡住。
4. **性能未实测**：场景约 900 个道具节点、没有 LOD 与合批，云端没有 GPU 无法测帧率。
5. 动作是脚本关键帧动画，攻击不分职业；敌人蒙皮自动计算；装备是刚体（详见 `ASSET_REGISTRY.md`）。
6. 环境：模型面数偏低、崖壁阶梯状、地表混合有方块感、无水面。
7. 游戏标题、单位名、区域名仍是占位名；没有存档（关闭游戏即丢失进度）；没有商人 NPC 形象。
8. 资产许可证：bard、敌人、灌木、岩石等“用户提供”的资产来源未核实。
9. 旧 2D 战斗场景未维护。单位头顶血条里的名字很小。
10. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块；`prepare_forest_vertical_slice_assets.py` 依赖本地源模型，云端无法运行。

## 下一阶段任务

第一轮完整化开发到此结束。下一阶段是人工试玩、资产审核、美术精修与体验优化：

1. 在真实 Windows 上完整试玩 v0.6.0，记录问题（难度、节奏、音频、性能、卡住点）。
2. 按 `ASSET_REGISTRY.md` 审核资产：核实许可证，决定哪些模型 / 动作 / 音频需要替换。
3. 根据试玩反馈定向修改，而不是继续铺新内容。
