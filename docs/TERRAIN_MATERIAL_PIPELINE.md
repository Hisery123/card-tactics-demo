# Terrain Material Pipeline

本文定义 Terrain Kit 第二阶段的材质与混合规范，并受 `PROJECT_DEVELOPMENT_GUIDELINES.md` 约束。

## 1. 生产架构

```text
TerrainMapData（语义：G / D / P / ...）
    ↓
TerrainMapBuilder（生成共享网格与 RGBA 权重）
    ↓
TerrainMaterialSet（至多四个同批次材质层）
    ↓
terrain_pbr_blend.gdshader（PBR 采样与柔和混合）
```

地形层、装饰层和玩法层继续分离。本阶段不把树、石头、草簇或 Gameplay Object 焊入地形。

## 2. 目录结构

```text
res://art/environments/terrain_kit/
├── models/                  # 共享地形几何、外缘/悬崖几何
├── textures/
│   ├── grass/
│   ├── dirt/
│   ├── path/
│   ├── shared/
│   ├── masks/              # 可选烘焙 control map
│   └── overlays/
└── props/                   # 独立系统，本阶段不使用

res://resources/terrain/
├── materials/              # TerrainMaterialLayer / TerrainMaterialSet
├── maps/
└── tiles/                  # Scene Tile fallback 与边缘几何

res://scripts/terrain/
res://shaders/terrain/
res://scenes/terrain/
res://tools/blender/terrain/
```

## 3. 每个材质层的 PBR 套图

正式资源必须使用一致分辨率、texel density 和 UV 方向：

```text
terrain_<surface>_base_color.png   # sRGB；禁止烘焙固定方向光影
terrain_<surface>_normal.png       # Non-Color；OpenGL/Y+ 法线
terrain_<surface>_roughness.png    # Non-Color；白=粗糙
terrain_<surface>_metallic.png     # Non-Color；自然土/草通常为黑
terrain_<surface>_ao.png           # Non-Color；仅微遮蔽，不烘焙大阴影
```

建议原型 1024²，Vertical Slice 依据镜头与 texel density 决定 1024²/2048²。所有贴图启用 mipmap、线性过滤和各向异性过滤。Base Color 使用 `source_color`，其余数据贴图不做 sRGB 转换。

当前 SVG 是可运行的占位套图，只用于验证管线，不能当作正式美术交付。

## 4. Blend Mask

默认模式由 `TerrainMapBuilder` 从语义网格生成顶点色 RGBA 权重：

- R：grass
- G：dirt
- B：path
- A：第四层/预留 biome

相邻格中心之间使用平滑双线性权重，因此 grass↔dirt、grass↔path 会自动形成柔和边界，不再要求每种过渡方向都制作独立 GLB。

`blend_subdivisions_per_cell` 决定边界几何采样密度；建议 4–8。`blend_sharpness` 决定材质边界硬度。对于美术手绘的大型地图，也可给 Builder 指定 RGBA `control_map`；其 UV 使用 UV2，四通道定义相同。

单个 pass 上限为四层。扩展 sand、snow、mud 时，新增 `TerrainMaterialLayer` 并分配 token/channel；超过四层时应按 biome/chunk 分材质集，或在 Production 阶段升级 texture array/virtual texturing，而不是无限堆 sampler。

## 5. Blender 职责调整

继续保留为 Mesh：

- 共享低模地表网格或带真实高差的 chunk
- 地图外缘、断面、悬崖、台阶
- 会改变轮廓、碰撞或导航的几何

改为 Material / Mask：

- grass、dirt、path 的表面外观
- grass↔dirt 与 path↔grass 的平面过渡
- 泥斑、磨损、稀疏草等不改变轮廓的变化

因此旧 `tile_transition_*` 和平面 `tile_path_*` GLB 保留为兼容/回退原型，但正式地图不再依赖它们。Edge Tile 仍有价值，因为它负责真实侧壁和地图轮廓，而不是只负责颜色。

Blender 中材质节点必须保持可被 glTF 识别的 Principled BSDF：Base Color、Normal、Roughness、Metallic。AO 可独立导出供 Godot Shader 使用；不要把 AO、灯光、高光或阴影烘进 Base Color。

## 6. Demo

打开 `res://scenes/terrain/terrain_kit_demo.tscn`。10×10 的 `TerrainMapData` 仍定义外围 grass、中心 dirt 和 path，但 Builder 现在输出单个细分共享地表，通过材质权重自动混合。

可调参数：

- `TerrainMapData.cell_size`：语义格尺寸
- `TerrainMapBuilder.blend_subdivisions_per_cell`：过渡细腻度/顶点成本
- `TerrainMaterialSet.blend_sharpness`：边界软硬
- `TerrainMaterialLayer.uv_tiles_per_meter`：贴图密度
- `TerrainMaterialLayer.normal_strength`：法线强度

## 7. 渲染器边界

Shader 使用 Godot 4 标准 spatial PBR 输出（ALBEDO、NORMAL_MAP、ROUGHNESS、METALLIC、AO），目标为 Forward+。当前项目全局仍配置为 Compatibility；本阶段不擅自切换渲染器，以免对角色、UI、世界场景和现有 Shader 造成未经回归验证的影响。正式进入 Vertical Slice 渲染验收时，应单独切换 Forward+ 并对全项目做视觉与性能回归。
