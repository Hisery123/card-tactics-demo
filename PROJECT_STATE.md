# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-10（迁移至 card-tactics-demo 并整合两个仓库）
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
| 全流程验证（应 14 步全过） | `bash tools/cloud/verify_env.sh --with-export` |
| 导入资源 | `godot --headless --import` |
| 无头运行游戏 / 场景 | `godot --headless --quit-after 120 [res://场景.tscn]` |
| 截取真实画面（软件渲染） | `bash tools/cloud/screenshot.sh res://场景.tscn 输出.png [帧数]` |
| 运行 Blender 脚本 | `blender --background --python <脚本> -- <参数>` |
| 打包 | `bash tools/cloud/export_game.sh [linux\|windows\|all] [release\|debug]` → `build/` |
| UI 全流程截图（主要界面 9 张） | `bash tools/cloud/screenshot_ui_flow.sh <输出目录>` |
| UI 流程自动检查（无头） | `godot --headless --script res://tools/cloud/check_ui_flow.gd` |
| VFX 回归测试（新仓库自带） | `godot --headless --script res://tools/vfx_regression.gd` |
| 重新生成图标 | `python3 tools/ui/generate_icons.py` 后 `godot --headless --import` |
| 重新渲染角色头像 | 见 `tools/ui/render_portrait.gd` 文件头 |
| 重新生成 UI 主题 | `godot --headless --script res://tools/ui/build_fantasy_theme.gd` |

- Godot 4.7-stable；Blender 5.2.5（`bpy` 模块 + `tools/cloud/blender_cli.py`，仅后台模式）。
- 验证细节与限制见 `docs/CLOUD_ENV_VERIFICATION.md`。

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

1. 游戏标题「CARD TACTICS / 卡牌战棋 · 试玩版」和上面的单位、区域名称是占位名，等用户定。
2. 探索场景 `world_vertical_slice` 仍是灰盒地面和胶囊体敌人；进入战斗后敌人才换成正式模型。森林战场场景（地形、道具齐全）尚未接入正式流程。
3. 敌人头像仍是图标（三种敌人共用同一个模型）；两位英雄共用同一个模型和头像。
4. 单位头顶血条里的名字很小，等角色模型阶段一起重做。
5. 卡牌插画是「色块 + 图标」风格，不是手绘插画；云端没有图像生成手段。
6. 旧 2D 战斗（`scenes/battlefield.tscn`、`scripts/battle_ui.gd`）共用同一个卡牌模板但没有重新排版，属于遗留原型，未验证外观。
7. 游戏内尚无任何音频。
8. 云端只能验证静态画面；动效流畅度、悬停手感、全屏切换需要在真实 Windows 上验收。
9. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块。
10. `tools/blender/environment/prepare_forest_vertical_slice_assets.py` 依赖本地 `D:\art\asset\` 下的源模型，这些源文件不在仓库里，云端无法运行该脚本（成品 GLB 已在仓库中，不影响游戏）。
11. 全新克隆后第一次 `godot --headless --import` 会打印若干字体加载错误（默认主题先于字体导入被加载），导入本身成功，再运行不再出现。
12. 旧仓库的 `VFX_SYSTEM.md` 提到的 `tools/vfx_capture.gd` 本阶段未运行。

## 下一阶段任务

1. 把森林战场的地形与道具接入正式流程（探索场景与遭遇战），替换灰盒地面。
2. 探索场景的敌人换用已有的 `enemy_visual_3d` 模型；用 `tools/ui/render_portrait.gd` 为敌人模型拍头像替换图标。
3. 补齐角色与敌人的攻击、受击、倒下动画；重做单位头顶血条。
4. 音频，以及在真实 Windows 上对动效和 VFX 的验收反馈修正。
