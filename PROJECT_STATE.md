# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-10（主菜单与正式入口阶段）

## 最终目标

把卡牌战棋原型做成具有完整 UI、地图、模型、动画、特效和完整流程的可玩商业独立游戏 Demo，
全程在云端 Linux 环境开发，不依赖本地电脑。视觉效果由用户最终验收。

**规则约束**：保留当前代码中的游戏规则、战斗机制和数据驱动架构（Card / Terrain / World Resource）。
`CODEX_DEVELOPMENT.md` 是旧文档，**不要**依据它恢复或修改当前的行动拍机制；以现有代码行为为准。

## 云端环境

| 用途 | 命令 |
| --- | --- |
| 安装工具链（幂等） | `bash tools/cloud/setup_env.sh` |
| 全流程验证（应 12 步全过） | `bash tools/cloud/verify_env.sh --with-export` |
| 导入资源 | `godot --headless --import` |
| 无头运行游戏 / 场景 | `godot --headless --quit-after 120 [res://场景.tscn]` |
| 截取真实画面（软件渲染） | `bash tools/cloud/screenshot.sh res://场景.tscn 输出.png [帧数]` |
| 运行 Blender 脚本 | `blender --background --python <脚本> -- <参数>` |
| 打包 | `bash tools/cloud/export_game.sh [linux\|windows\|all] [release\|debug]` → `build/` |
| 重新生成 UI 主题 | `godot --headless --script res://tools/ui/build_fantasy_theme.gd` |

- Godot 4.7-stable；Blender 5.2.5（`bpy` 模块 + `tools/cloud/blender_cli.py`，仅后台模式）。
- 验证细节与限制见 `docs/CLOUD_ENV_VERIFICATION.md`。

## 当前游戏流程

主菜单 `scenes/ui/menu/main_menu.tscn`（正式主场景）→「开始游戏」→ `scenes/world/world_vertical_slice.tscn`
→ 遭遇战进入 `scenes/battlefield_25d.tscn` → 战斗结束返回世界。

## UI 架构（新增，后续 UI 均应沿用）

- **主题**：`resources/ui/fantasy_theme.tres`，由 `tools/ui/build_fantasy_theme.gd` 生成。改配色/字号时改脚本并重新生成，
  不要在各场景里写零散的 override。已有变体：`TitleLabel`、`HeaderLabel`、`HintLabel`、`MainMenuButton`。
- **字体**：`art/ui/fonts/`，Cinzel（标题拉丁文）+ Noto Serif SC（正文与中文），均为 SIL OFL 许可，许可文件同目录。
  `resources/ui/fonts/font_display.tres` / `font_body.tres` 是带中文回退的组合字体。
- **设置**：自动加载 `GameSettings`（`scripts/core/game_settings.gd`）负责读取、应用、保存 `user://settings.cfg`
  （显示模式、垂直同步、主音量）。UI 只读写它的属性。
- **主菜单背景**：`shaders/ui/menu_backdrop.gdshader` 程序化生成的黄昏山林，是正式主视觉图到位前的占位，
  届时把 `Backdrop` 节点换成贴图即可。

## 已完成

- 云端工具链、验证、打包、截图脚本（`tools/cloud/`），`export_presets.cfg`（Linux、Windows）。
- 修复 `ConeMesh`、`terrain_edge_builder.gd` 解析错误、地形材质集数组类型错误；全项目加载检查 0 失败。
- 奇幻风格主菜单（开始游戏 / 设置 / 退出游戏）、设置面板、淡入淡出转场；设置了正式主场景。
- 导出的游戏可直接启动进入主菜单（已用 Linux 包 PCK 无头验证；Windows 包未在真实 Windows 上运行过）。

## 已知问题与待定事项

1. 游戏标题「CARD TACTICS / 卡牌战棋 · 试玩版」是占位名，等用户定名。
2. 世界探索场景与战斗场景仍是灰盒外观和默认字体，尚未套用新主题。
3. 进入世界后没有返回主菜单 / 暂停菜单；「开始游戏」也不会重置 `WorldState`（目前只在启动时为初始状态）。
4. 软件渲染截图中 `scenes/terrain/forest_battlefield_20x20.tscn` 只看到树和灌木，没有看到地面，原因未查（下一阶段做地形时处理）。
5. 游戏内尚无任何音频，主音量设置暂时没有可听效果。
6. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块；无 GPU，性能与动态效果无法在云端验收。

## 下一阶段任务（用户已确认方向）

完整战斗 UI、卡牌美术、地形、角色模型及动画。建议顺序：

1. 战斗 UI 与世界 HUD 套用 `fantasy_theme`，重做卡牌视图、行动槽、队伍面板。
2. 暂停菜单与返回主菜单，新游戏时重置 `WorldState`。
3. 查清并修好森林战场地面不可见的问题，接入地形套件。
4. 用 Blender 脚本建立角色 / 道具的可重复生产管线（建模、绑定、动画、GLB）。
