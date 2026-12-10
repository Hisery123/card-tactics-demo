# PROJECT_STATE

> 给新会话的交接文档。开始工作前先读 `AGENTS.md` 与 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md`。
> 最后更新：2026-12-10（云端环境搭建阶段）

## 最终目标

把卡牌战棋原型做成具有完整 UI、地图、模型、动画、特效和完整流程的可玩 Demo，
全程在云端 Linux 环境开发，不依赖本地电脑。保留现有核心玩法（双行动拍同步结算，见
`CODEX_DEVELOPMENT.md`）与数据驱动架构（Card / Terrain / World Resource）。

## 云端环境

| 用途 | 命令 |
| --- | --- |
| 安装工具链（幂等，已装好时约 2 秒） | `bash tools/cloud/setup_env.sh` |
| 全流程验证 | `bash tools/cloud/verify_env.sh [--with-export]` |
| 导入资源 | `godot --headless --import` |
| 运行场景 | `godot --headless --quit-after 120 res://scenes/battlefield_25d.tscn` |
| 运行工具脚本 | `godot --headless --script res://tools/cloud/check_project.gd` |
| 运行 Blender 脚本 | `blender --background --python <脚本> -- <参数>` |
| 打包 | `bash tools/cloud/export_game.sh [linux\|windows\|all] [release\|debug]` → `build/` |

- Godot 4.7-stable；Blender 5.2.5（`bpy` 模块 + `tools/cloud/blender_cli.py` 封装，仅后台模式）。
- 工具安装在 `~/.local/share/card-tactics-tools`，不进仓库。
- 云端环境 `card-tactics-prototype` 的启动脚本会自动调用 `setup_env.sh`；若新会话里没有 `godot` 命令，手动运行一次即可。
- 验证细节与限制见 `docs/CLOUD_ENV_VERIFICATION.md`。

## 已完成

- 云端工具链安装脚本、验证脚本、打包脚本（`tools/cloud/`）。
- `export_presets.cfg`：Linux、Windows Desktop 两个预设。
- Blender 管线冒烟测试资产脚本 `tools/blender/smoke/generate_smoke_asset.py`（非正式美术，输出到被忽略的 `tmp_cloud_verify/`）。
- `tools/blender/terrain/generate_terrain_kit.py` 的默认输出路径由 Windows 绝对路径改为相对仓库路径。
- 实际验证：项目导入、两个核心场景运行、Blender→GLB→Godot 导入、Linux/Windows 导出。

## 已知问题

1. `forest_tree_prototype.tscn` 使用不存在的 `ConeMesh`，连带 `forest_battlefield_20x20` 场景报错。
2. `scripts/terrain/terrain_edge_builder.gd:64` 解析错误，`terrain_kit_demo` 场景报错。
3. `project.godot` 没有主场景，导出的游戏无法独立启动。
4. `scripts/terrain/` 下 7 个 `.gd.uid` 未提交，导入后会出现未跟踪文件。
5. 云端无 GPU：画面、截图、着色器效果尚无验证手段。
6. `download.blender.org` 被网络策略拒绝，只能用 `bpy` 模块。

因问题 1、2，`verify_env.sh` 的 `project_load_check` 步骤目前会失败，这是预期状态，修复后应全绿。

## 下一阶段任务

1. 修复已知问题 1、2、4，让 `verify_env.sh` 全部通过。
2. 确定游戏入口流程并设置主场景（需要设计决定：主菜单 → 世界探索 → 战斗）。
3. 决定视觉验证方案（例如软件渲染截图），否则美术与 UI 工作无法在云端验收。
4. 按 `docs/PROJECT_DEVELOPMENT_GUIDELINES.md` 的资产规范，用 Blender 脚本建立角色与道具的可重复生产管线。
5. 之后再进入 UI、地图、动画、特效与完整流程的内容制作。
