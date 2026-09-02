# Terrain Kit Art Direction — Painterly Grassland

## 1. 参考图的职责

Image2 生成图仅作为视觉方向参考，用于定义：

- 手绘风格
- 色彩关系
- 地表细节密度
- 草地、泥地、道路与过渡的形状语言
- Tile Kit 的资产覆盖范围

参考图不得直接裁切、透视矫正后作为最终地图或 Albedo。图中包含展示相机、环境光、阴影、描边和厚板侧面，这些信息不属于可平铺地表纹理。

## 2. 目标风格

整体目标：适合固定斜俯视视角的明亮、温暖、低噪声西方奇幻草地。

### Dirt

- 主色：暖赭黄、蜂蜜棕，而非灰泥或红土。
- 亮度变化柔和，以宽笔触状色块为主。
- 小尺度细节控制在角色脚下仍可读，但不能形成高频噪点。
- Roughness 较高，避免湿亮或塑料感。
- 法线强度低至中等，只表现浅压痕和松散土层。

建议占位色：

```text
Light dirt  #B98243
Mid dirt    #97632F
Dark dirt   #68421F
```

### Grass

- 主色：偏黄的鲜绿色，不使用冷蓝绿。
- 草叶方向应有手绘变化，但宏观颜色块保持平静。
- 草地边缘可有少量向泥地伸出的叶片剪影。
- 不在基础地表中建模独立高草；高草属于 Decoration 或 Gameplay Layer。

建议占位色：

```text
Light grass #93B72C
Mid grass   #668F1F
Dark grass  #3F6518
```

### Path

- 比普通泥土略浅、略暖，保证道路从草地中可读。
- 宽度约为单个 Tile 的 28%–36%。
- 边缘轻微弯曲，不使用机械直线。
- 中心可有轻微磨损变化，但不要加入固定石头或道具。

## 3. 2.5D 可读性预算

- 中央可行走区域保持低对比、低凸起。
- 大色块优先，小碎纹理次之。
- 单个 2m Tile 内最多出现 2–3 个主要明暗块。
- 地面最亮区域不得接近单位 UI、技能预览或选中轮廓的亮度。
- Albedo 不包含固定方向阴影或高光。
- Normal 不模拟高于约 2–4cm 的视觉凸起；更大形体使用独立 Mesh/Prop。

## 4. Tile Kit 清单

### Phase A — Minimum Playable Kit

```text
tile_base_grass_a
tile_base_grass_b
tile_base_dirt_a
tile_base_dirt_b

tile_transition_grass_dirt_straight_a
tile_transition_grass_dirt_corner_in_a
tile_transition_grass_dirt_corner_out_a

tile_path_straight_a
tile_path_curve_a
tile_path_end_a
tile_path_t_a
tile_path_cross_a
```

### Phase B — Outer Edge Kit

```text
tile_edge_outer_grass_straight_a
tile_edge_outer_grass_corner_in_a
tile_edge_outer_grass_corner_out_a
tile_edge_outer_dirt_straight_a
tile_edge_outer_dirt_corner_in_a
tile_edge_outer_dirt_corner_out_a
```

只有地图外沿 Tile 显示土层侧面或断面。内部 Base、Transition 和 Path Tile 的边缘必须无倒角、无描边并保持完全共面。

### Phase C — Optional Detail Layer

```text
overlay_dirt_patch_a
overlay_dirt_patch_b
overlay_sparse_grass_a
overlay_sparse_grass_b
overlay_path_worn_a
```

Overlay 使用独立 Decal、轻量 Mesh 或材质 mask，不改变 Tile 的 Gameplay 类型。

## 5. 正式材质结构

基础材质集：

```text
grass_albedo
grass_normal
grass_roughness

dirt_albedo
dirt_normal
dirt_roughness

path_albedo
path_normal
path_roughness
```

过渡 Tile 推荐使用：

```text
统一 Tile Mesh
+ grass/dirt PBR 材质集
+ vertex color 或独立 blend mask
+ Godot terrain blend shader
```

不要为每个方向烘焙一份完全不同的大纹理。Straight、Corner 和 Path 优先通过 mask 与旋转复用。

## 6. Blend Mask 规范

- 白色：主表面 A，例如 grass。
- 黑色：主表面 B，例如 dirt。
- 灰度：柔和混合区域。
- Tile 外边界必须满足规则定义，避免相邻 Tile 出现断裂。
- 过渡宽度建议占 Tile 的 12%–22%。
- 边缘加入低频波动和少量草叶形状，但不得形成无法旋转复用的强识别图案。

## 7. 几何规范

- 内部 Tile：平面或极低起伏，无可见侧面。
- 外沿 Tile：允许显示统一深度的土层侧面。
- 顶面基准高度完全一致。
- Geometry 只承担轮廓和低频起伏，细节主要由 PBR 与 mask 表现。
- Props、草簇、石头和树始终保持独立。

## 8. 验收标准

### 单块检查

- 正交顶视图下可无缝平铺。
- 旋转 90° 后没有光照方向错误。
- 没有固定阴影、白边或展示背景。
- PBR 通道语义正确。

### 组合检查

- 5×5 重复排列时接缝不可见。
- 10×10 地图中不会形成明显棋盘重复。
- Transition 的颜色和草叶密度连续。
- Path 宽度在 Straight、Curve、T 和 Cross 间一致。
- 斜俯视战斗中单位、选中轮廓和 AimPreview 比地面更醒目。

## 9. 原型与生产边界

当前 Blender 生成器使用材质区域和占位颜色，适合验证尺寸、规则和旋转。

> 这个方案可以用于原型，但不推荐作为正式生产方案。

进入 Vertical Slice 美术质量前，应补充正式无缝 PBR、Blend Mask、Godot 混合 Shader 和 A/B 变化块，并移除内部 Tile 的概念展示式厚板外观。
