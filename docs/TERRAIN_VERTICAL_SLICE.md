# Terrain Vertical Slice

本阶段验证一条完整而可复制的森林战场生产链，而不是继续增加地形资产数量。

## 1. Vertical Slice 入口

打开：`res://scenes/terrain/forest_battlefield_20x20.tscn`

该场景继承现有 `battlefield_25d.tscn`，因此卡牌、单位、瞄准、AI、结算和 UI 仍走原系统。仅禁用旧 Ground 的视觉与碰撞，并挂接新的三层地图结构：

```text
ForestBattlefield20x20
├── TerrainLayer
│   ├── Surface              # TerrainMapBuilder + PBR Blend
│   └── Edges                # TerrainEdgeBuilder + 独立 Cliff Mesh
├── DecorationLayer
│   └── Props                # TerrainPropBuilder
└── GameplayLayer
    ├── BattleArea
    ├── PlayerSpawn1/2
    └── EnemySpawn1/2/3
```

## 2. 当前是否可进入 Vertical Slice

现在可以进入“生产流程验证型 Vertical Slice”，因为：

- Terrain 语义、PBR 材质和渲染网格分离。
- Edge/Cliff 是独立 Mesh，不污染 Surface Shader。
- Props 使用 Definition + Placement + Builder，不焊入 Terrain。
- Gameplay Spawn/BattleArea 与视觉层分离。
- Forest Battlefield 复用现有可玩战斗场景，不复制战斗代码。

它还不是 Production 完成态。正式生产前仍需要编辑器刷子、chunk/LOD/MultiMesh、Navigation 烘焙策略、正式 PBR 和正式 Prop 资产。

## 3. 高度与 Edge/Cliff

`TerrainMapData.height_rows` 是与语义网格同尺寸的逗号分隔高度数据。空数组表示全平面。

Surface Builder 为每个 cell 生成水平地表；相邻 cell 高度不同时，`TerrainEdgeBuilder` 从较高一侧生成独立垂直 Cliff Mesh。地图外沿则下落到 `TerrainEdgeProfile.outer_floor_y`。

Edge Profile 可配置：

- outer floor Y
- surface overlap
- 是否生成外边界
- 是否生成内部高度断面
- 最小悬崖高度
- Edge 材质

Surface 与 Edge 分离后，替换悬崖 Mesh/材质不会影响 Grass/Dirt/Path Shader。

## 4. Prop Placement

资源职责：

```text
TerrainPropDefinition
├── prop_id
├── PackedScene
├── tags
├── footprint_cells
└── blocks_movement

TerrainPropPlacement
├── definition
├── cell
├── local_offset
├── quarter_turns
└── uniform_scale

TerrainPropMapData
└── placements[]
```

第一版使用显式 Placement Resource，适合版本控制和未来编辑器工具。后续 Inspector/Dock 刷子只需要编辑 PropMapData，无需改 Builder。

当前 Tree/Rock/Bush 是极低成本的几何占位资产，只用于验证目录、实例化、旋转、缩放和层级分离，不代表目标美术质量。它们默认不阻挡移动；是否阻挡应由 Gameplay/Navigation authoring 明确决定。

## 5. 20×20 Demo 内容

- 2m cell，共 40m × 40m。
- Grass 外围和 Dirt 中央战斗区。
- 十字 Path。
- 外圈降低 0.6m，验证内部高度 Cliff。
- 地图外边界下降到 -1.4m。
- 7 个稀疏占位 Props，避开中央战斗区。
- 2 个 Player Spawn、3 个 Enemy Spawn。
- 30m × 24m BattleArea。

## 6. 下一阶段边界

合理的后续顺序：

1. 用户人工验证战斗、镜头、边界和可读性。
2. 替换正式 PBR 材质与 1–2 套正式 Prop。
3. 做 Prop/Height 编辑器刷子。
4. 明确 Navigation 与阻挡规则。
5. 地图规模扩大后加入 chunk 与 MultiMesh。

不要在当前验证通过前批量制作森林 Props，也不要把 Decoration 碰撞隐式混入 Terrain Builder。

正式 Tree/Rock/Bush/Cliff 的交付规格参见 `ENVIRONMENT_ASSET_SPEC.md`。
