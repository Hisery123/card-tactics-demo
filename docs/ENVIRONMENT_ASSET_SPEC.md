# Environment Art Production Specification

本规范适用于 Forest Battlefield 第一批可展示资产。Terrain Pipeline 保持不变；资产通过现有 `TerrainPropDefinition` 和 `TerrainEdgeProfile` 接入。

## 1. 通用交付合同

```text
art/environments/forest/
├── source/                  # .blend，原始制作文件
├── models/                  # .glb，运行时模型
├── textures/
│   ├── shared/
│   ├── trees/
│   ├── rocks/
│   ├── bushes/
│   └── cliffs/
└── materials/

resources/environment/forest/
├── trees/
├── rocks/
├── bushes/
└── cliffs/

scenes/environment/forest/
├── trees/
├── rocks/
├── bushes/
└── cliffs/
```

命名：`env_forest_<type>_<variant>_<lod>`，例如 `env_forest_tree_pine_a_lod0.glb`。

统一要求：

- Blender Z-up，Godot Y-up；单位为米。
- Pivot 位于地面接触点的水平中心。
- 应用 Scale/Rotation 后导出，GLB 根节点 Scale 为 1。
- Base Color 不烘焙固定灯光或投影。
- Normal 使用 OpenGL/Y+；Roughness、Metallic、AO 为 Non-Color。
- 一个小型资产尽量一个材质；同类资产优先共享 Texture Atlas。
- Scene Wrapper 承载碰撞、LOD、阴影和后续交互，GLB 只承载视觉。
- `TerrainPropDefinition.asset_status` 必须明确标记 Placeholder、Vertical Slice 或 Production。

## 2. Tree

第一批需求：2 个松树轮廓变体，不需要更多树种。

- 高度：5–7m；树冠最低可见部分避免遮挡中央战斗区。
- LOD0：建议 2k–6k triangles；LOD1：约 40–60%；LOD2/billboard 后续再做。
- 材质：树干和树冠最多两个材质，优先共享 2048 Atlas。
- Alpha foliage 需要可控 alpha scissor，避免大量透明 overdraw。
- 第一批树放在战斗区域外围，默认不参与卡牌选中。
- 若阻挡移动，使用简化 Capsule/Box Proxy，不使用 Mesh 精确碰撞。

验收重点：2.5D 镜头下轮廓清楚、不过度遮挡单位、树冠暗部不糊成黑块。

## 3. Rock

第一批需求：3 个共享材质的岩石变体。

- 尺寸：0.5–1.8m，允许统一缩放 0.8–1.2。
- LOD0：建议 200–1200 triangles。
- 使用同一 Trim/Atlas 或同一 tiling rock material。
- Pivot 位于底面中心；底部应能轻微埋入地面。
- 只有明确的 Gameplay Rock 才建立简化 Convex/Box 碰撞。

验收重点：法线连续、接地自然、没有烘焙方向性黑影、颜色不抢单位。

## 4. Bush

第一批需求：2 个灌木轮廓变体。

- 高度：0.5–1.1m。
- LOD0：建议 300–1500 triangles。
- 优先卡片叶片或低模叶簇；控制透明层数和 overdraw。
- 默认 Decoration-only，不阻挡移动、不参与射线目标选择。
- 与 Grass Surface 保持色相关联，但需要略暗，保证边界可读。

验收重点：远景不闪烁、mipmap 后不消失、不会在单位脚边形成高频噪声。

## 5. Cliff

第一批需求：1 套可平铺 Cliff 材质，以及可选的顶部/底部 trim；不是完整焊死悬崖模型。

- 由 `TerrainEdgeBuilder` 继续生成侧壁几何。
- Cliff Base Color/Normal/Roughness/AO 必须纵向可平铺。
- 建议 1024–2048；自然岩石 Metallic 固定为 0。
- 禁止把 Grass Surface 烘进 Cliff Base Color；顶部草沿属于独立 trim/edge variation。
- 若后续需要不规则轮廓，增加可替换 Edge Mesh Profile，不修改 Surface Builder。

验收重点：垂直 UV 比例一致、转角接缝不明显、与 Surface 没有黑缝或 Z-fighting。

## 6. 当前资源闸门

目前三个 Primitive Prop 和 SVG Terrain Texture 只能验证技术流程，不满足展示质量。下一步应先制作：

1. 一套正式 Grass/Dirt/Path PBR。
2. 一套 Cliff PBR。
3. 2 Tree + 3 Rock + 2 Bush，共 7 个模块资产。

在这批资产完成并经过用户视觉验收之前，不建议继续开发 Scatter、Biome、天气、植被交互或复杂 LOD 系统。
