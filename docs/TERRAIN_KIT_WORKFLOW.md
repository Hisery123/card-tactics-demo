# Modular Terrain Kit Workflow

本文件定义 2.5D 战斗地图的模块化地形生产流程。全局原则同时受 `PROJECT_DEVELOPMENT_GUIDELINES.md` 约束。

具体手绘草地美术方向、色板、Blend Mask 和 Tile 覆盖范围参见 `TERRAIN_KIT_ART_DIRECTION.md`。
正式 PBR 套图、自动混合、材质层资源与 Blender 职责参见 `TERRAIN_MATERIAL_PIPELINE.md`。
首张 20×20 森林战场、Edge/Cliff、Prop Placement 与 Gameplay Layer 参见 `TERRAIN_VERTICAL_SLICE.md`。

## 1. 推荐目录结构

```text
res://art/environments/terrain_kit/
├── models/
│   ├── base/
│   ├── transition/
│   ├── path/
│   └── edge/
├── materials/
├── textures/
│   ├── grass/
│   ├── dirt/
│   ├── path/
│   └── overlays/
└── props/
    ├── trees/
    ├── rocks/
    └── foliage/

res://resources/terrain/
├── tiles/
└── maps/

res://scenes/terrain/
res://scripts/terrain/
res://scripts/tools/terrain/
res://tools/blender/terrain/
```

`props/` 永远不属于基础 Tile 数据。装饰与 Gameplay Object 使用独立系统摆放。

## 2. Tile 规格

- 默认尺寸：`2m × 2m`
- 默认厚度：`0.12m`
- Blender：Z-up，顶面位于 `Z = 0`
- Godot：Y-up，顶面位于 `Y = 0`
- 原点：Tile 水平中心、顶面高度
- UV0：每块 Tile 归一化到 `0..1`
- 建议纹理密度：所有 Tile 保持一致
- 基础 Tile 不包含树、石头、草丛、宝箱、碰撞或生成点
- 旋转：优先使用 Godot Y 轴 `90°` 增量旋转复用

## 3. 命名规范

格式：

```text
tile_<layer>_<surface>_<shape>_<variant>
```

基础地表：

```text
tile_base_grass_a
tile_base_grass_b
tile_base_dirt_a
tile_base_dirt_b
```

过渡：

```text
tile_transition_grass_dirt_straight_a
tile_transition_grass_dirt_corner_in_a
tile_transition_grass_dirt_corner_out_a
```

道路：

```text
tile_path_straight_a
tile_path_curve_a
tile_path_cross_a
tile_path_end_a
```

边缘：

```text
tile_edge_outer_grass_a
tile_edge_outer_dirt_a
tile_edge_corner_grass_in_a
tile_edge_corner_grass_out_a
```

可选覆盖层：

```text
overlay_dirt_patch_a
overlay_sparse_grass_a
overlay_path_worn_a
```

文件名、资源 ID 和场景根节点使用相同基础名称。避免 `1.glb`、`new_tile.glb`、`final2.glb` 等无语义名称。

## 4. 资源职责

### Terrain Base Layer

连续地面、基础材质和地表过渡。决定视觉地表，不直接携带装饰。

### Terrain Edge Layer

地图外沿、断面、悬崖边或不可见区域的收口。它不等价于 Gameplay 碰撞边界。

### Optional Detail Layer

以 Overlay、Decal 或独立轻量 Scene 提供重复变化。不能改变基础 Tile 的逻辑语义。

### Gameplay Layer

碰撞、可走性、Navigation、生成点与交互对象。第一版使用整张地图共享平坦碰撞，避免每 Tile 一个物理节点。

## 5. 生产流程

```text
Concept / AI Reference
    ↓
Remove baked lighting and perspective distortion
    ↓
Create seamless PBR texture set
    ↓
Generate or model standardized low-poly Tile
    ↓
Export GLB with stable names and material slots
    ↓
Create TerrainTileData resources
    ↓
Assemble map from semantic grid
    ↓
Validate seams, scale, performance and readability
    ↓
Add decoration and gameplay as separate layers
```

## 6. 当前快速方案与生产方案

### 当前快速方案

- Blender 脚本生成统一低模 Tile。
- GLB 内使用简单占位材质。
- Godot 使用语义字符网格生成地形。
- 通过旋转复用直线、转角和过渡块。
- 整张地图使用共享平坦碰撞。

用途：验证尺寸、接缝、规则选择、地图可读性和工具接口。

### 商业生产方案

- 正式无缝 PBR 材质与统一 texel density。
- Tile Set 完整覆盖边缘签名组合。
- 编辑器 Dock/Inspector 工具、刷子和规则预览。
- Chunk、MultiMesh 或 RenderingServer 批处理。
- Decoration Scatter、Navigation 和 Gameplay Authoring 分层。
- 自动化 LOD、导入预设、性能预算和资产验证。

当前脚本是可扩展原型，不应直接被视为最终地图编辑器。示例地图使用 10×10 语义网格验证草地、泥地、过渡和道路规则。

## 7. 现有图片接入

每种地表图片先整理为无缝、无固定光影的贴图，再准备：

```text
<surface>_albedo.png
<surface>_normal.png
<surface>_roughness.png
<surface>_ao.png        # 可选
```

推荐分辨率先使用 1024 或 2048。确保草地、泥地和道路具有一致 texel density。不要直接把带透视和完整场景光照的概念图作为 Albedo。

在 Blender 生成脚本的 `MATERIAL_TEXTURES` 中配置路径，即可在批量生成时写入 PBR 材质。没有贴图时会使用占位颜色，便于先验证拼接。

## 8. 扩展顺序

1. 补齐 grass/dirt 过渡组合。
2. 增加 path end、T junction、cross。
3. 增加地图外边缘与角落收口。
4. 增加 Overlay/Decal 变化层。
5. 独立实现 Decoration Layer。
6. 独立实现 Gameplay Authoring 与 Navigation。
7. 地图扩大后再引入 Chunk 和批处理，不在 10×10 原型中过早复杂化。
