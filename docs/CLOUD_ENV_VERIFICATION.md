# 云端开发环境验证报告

- 验证日期：2026-12-10
- 环境：Claude Code 云端容器，Ubuntu 24.04.5 LTS，x86_64，4 核 / 15 GB 内存，无 GPU、无显示器
- 复现方式：`bash tools/cloud/setup_env.sh && bash tools/cloud/verify_env.sh --with-export`

## 1. 工具链

| 工具 | 版本 | 安装方式 |
| --- | --- | --- |
| Godot | 4.7-stable（官方 Linux 编辑器二进制，`--headless` 运行） | GitHub Releases，SHA-512 校验 |
| Godot 导出模板 | 4.7-stable，仅保留 Linux x86_64 与 Windows x86_64 | GitHub Releases，SHA-512 校验 |
| Blender | 5.2.5 LTS，以官方 `bpy` Python 模块形式安装在独立 venv | PyPI |
| Python | 3.13（容器自带） | — |

Blender 版本与仓库现有 GLB 的生成器（`Khronos glTF Blender I/O v5.2.x`）一致。

`blender` 命令是 `tools/cloud/blender_cli.py` 提供的薄封装，支持
`blender --background --python x.py -- 参数`、`--python-expr`、打开 `.blend`、`--version`，
脚本内 `sys.argv` 布局与真实 Blender 相同。

## 2. 实际验证结果

以下均为 `verify_env.sh --with-export` 的实际运行结果。

| 步骤 | 结果 | 说明 |
| --- | --- | --- |
| `godot --headless --import` 导入现有项目 | 通过 | 全部贴图、GLB 完成导入，未改动任何已跟踪文件 |
| 运行 `scenes/battlefield_25d.tscn` 120 帧 | 通过 | 0 条引擎/脚本错误 |
| 运行 `scenes/world/world_vertical_slice.tscn` 120 帧 | 通过 | 0 条引擎/脚本错误 |
| Blender 后台程序化生成测试模型并导出 GLB | 通过 | 网格 + PBR 材质 + 2 骨骼绑定（自动权重）+ `sway` 关键帧动画 |
| Godot 导入该 GLB 并检查内容 | 通过 | MeshInstance3D、材质 `M_SmokePillar`、蒙皮、2 骨骼 Skeleton3D、AnimationPlayer 含 `sway` |
| 现有 `generate_terrain_kit.py --profile legacy` | 通过 | 生成 10 个 GLB，文件大小与仓库内版本逐一相同（字节不完全相同，未覆盖仓库资产） |
| 导出 Linux 包 | 通过 | `card_tactics.x86_64` 71 MB + `card_tactics.pck` 152 MB |
| 导出 Windows 包 | 通过（仅产出，未运行） | `card_tactics.exe` 105 MB + `.pck`；云端无法运行 Windows 程序 |
| 从打包后的 PCK 运行战斗场景 120 帧 | 通过 | 用编辑器二进制 `--main-pack` 加载，0 条错误 |
| 全项目加载检查（71 脚本 / 42 资源 / 33 场景） | **失败 4 项** | 均为仓库既有缺陷，见第 3 节 |

## 3. 发现的既有项目问题（本阶段未修改）

1. `scenes/terrain/props/forest_tree_prototype.tscn` 使用了不存在的 `ConeMesh` 类型，场景无法加载。
   连带导致 `forest_tree_prototype.tres`、`forest_battlefield_props_20x20.tres` 加载失败，
   `scenes/terrain/forest_battlefield_20x20.tscn` 运行时报 16 条错误。
   Godot 中圆锥应使用 `CylinderMesh` 并把 `top_radius` 设为 0。
2. `scripts/terrain/terrain_edge_builder.gd:64` 类型推断解析错误，脚本无法编译，
   `scenes/terrain/terrain_kit_demo.tscn` 运行时报 4 条错误。
3. `project.godot` 未设置 `application/run/main_scene`，导出的游戏直接启动会报
   “no main scene defined”。官方导出模板不允许命令行指定场景，所以目前导出的包无法独立运行。
4. `scripts/terrain/` 下 7 个脚本原先缺少 `.gd.uid` 文件，已由 Godot 4.7 导入时生成并随本分支提交。

核心战斗与世界探索场景不受以上问题影响。

## 4. 限制

- **网络**：`download.blender.org` 被当前环境的网络策略拒绝，因此没有安装 Blender 官方应用包，
  改用 PyPI 上的官方 `bpy` 模块。影响：没有 GUI；glTF 的 Draco / MeshOptimizer 压缩库不可用（项目当前未使用）。
  如需完整 Blender，需在环境的网络设置中放行该主机。
- **硬件**：无 GPU、无显示器。Godot 以 `--headless`（空渲染器）运行，逻辑、导入、导出可验证，
  但**画面渲染、截图、着色器视觉效果、帧率未验证**，本阶段也未尝试软件渲染。
- **平台**：Windows 包只验证了能产出，未验证能运行。未配置 macOS / 移动端 / Web 导出。
- **云端环境启动脚本**：已保存到名为 `card-tactics-prototype` 的云端环境，但尚未在全新会话中实际跑过；
  且需本分支合并到默认分支后才会生效（脚本位于仓库内）。

## 5. 第二阶段补充（主菜单阶段）

- 第 3 节的问题 1、2、3 已修复；另外修复了 `terrain_material_set_prototype.tres` 中 `layers`
  数组类型写成了材质集脚本自身、导致地形材质层加载不进来的问题。
- `verify_env.sh --with-export` 现在 12 步全部通过，全项目加载检查 0 失败、0 条错误输出。
- **软件渲染可用**：容器自带 Xvfb 与 Mesa llvmpipe（OpenGL 4.5），`bash tools/cloud/screenshot.sh <场景> <输出.png>`
  可得到 1600×900 的真实画面，单张约 8 秒。已实际截取主菜单、设置面板、世界探索场景。
  仅适合抽查静态画面：没有 GPU，帧率和性能数据没有参考价值，动态效果仍需人工验收。
- 未验证：Windows 包在真实 Windows 上的运行情况；全屏切换与垂直同步在真实显示器上的表现。
