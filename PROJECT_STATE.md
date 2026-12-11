# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-11（角色模型与动画系统阶段，v0.5.0）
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

## 当前游戏流程

主菜单 →「开始游戏」（重置 `WorldState`）→ 世界探索 `scenes/world/world_vertical_slice.tscn`
→ 走进遭遇区，原地进入战斗（`WorldCombatController` 激活内嵌的 `battlefield_25d` 会话）
→ 规划 → 结算 → …… → 胜利 / 败北界面 → 点「继续」回到探索。任何游戏场景按 Esc 打开暂停菜单
（继续 / 设置 / 返回主菜单 / 退出）。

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

## 已知问题与待定事项

1. 游戏标题、单位名、区域名仍是占位名。
2. 新动作是脚本写的关键姿势动画：没有手指、没有武器轨迹，攻击对所有单位都是右手挥击（弓手不会拉弓，法师用法杖挥击 / 双手前推施法）。
3. 敌人蒙皮权重是按距离自动算的，肩部、髋部和披挂物在大动作下会有拉伸；装备是刚体，斗篷不会飘动，倒地时会穿插。
4. 两名英雄仍是同一张脸和同一套衣服，靠帽子、斗篷、武器和色调区分；装备是低多边形顶点色风格，和写实贴图的角色本体有风格差。
5. 死亡单位的尸体会留在战场上直到战斗会话结束；受击动画在单位移动中也会播放（会有短暂滑步）。
6. 环境方面的遗留问题不变：模型面数偏低、崖壁阶梯状、地表混合有方块感、固定镜头下东南侧高树可能遮挡、无水面。
7. 每张地图只有一场原地遭遇战（同一场景放第二场需要先定规则）。
8. 资产许可证：bard、敌人、灌木、岩石等“用户提供”的资产来源未核实，见 `ASSET_REGISTRY.md`。
9. 游戏内尚无音频。旧 2D 战斗场景未维护。单位头顶血条里的名字很小。
10. 云端只能看静态画面和录制的低帧率视频；动作手感、帧率需要在真实 Windows 上验收。
11. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块；`prepare_forest_vertical_slice_assets.py` 依赖本地源模型，云端无法运行。

## 下一阶段任务

1. 根据用户对 v0.5.0 的验收意见，定向修改或替换模型与动作（优先：敌人蒙皮、攻击 / 施法动作、英雄 2 的专属外观）。
2. 职业化动作：弓手拉弓、法师持杖施法等按单位区分的 Attack / Cast。
3. 音频（脚步、攻击、技能、环境音、音乐）。
4. 更多遭遇战与规则决定、商人 NPC、性能优化（LOD、合批）。
