# 森林角色 v1 · 静态美术初版

Godot 资源目录为 `res://art/characters/forest_v1/`。各 GLB 已嵌入底色贴图。单独的 PNG 与嵌入版本一致，供后续修改。仅包含模型，无骨架、动画、脚本和场景接入。项目基准为 art/characters/enemy/enemy_base_v01.glb（高 1.884）。Y 向上，脚底 Y=0，正面朝 +Z，尺寸按米计。

|角色|模型相对路径|底色贴图相对路径|三角面|高度|
|---|---|---|---:|---:|
|强盗弓箭手|[models/bandit_archer.glb](models/bandit_archer.glb)|[textures/bandit_archer_albedo.png](textures/bandit_archer_albedo.png)|9336|1.79|
|强盗劫掠者|[models/bandit_raider.glb](models/bandit_raider.glb)|[textures/bandit_raider_albedo.png](textures/bandit_raider_albedo.png)|9264|1.89|
|丧钟审判官|[models/deathknell_inquisitor.glb](models/deathknell_inquisitor.glb)|[textures/deathknell_inquisitor_albedo.png](textures/deathknell_inquisitor_albedo.png)|9264|1.92|
|树妖|[models/dryad.glb](models/dryad.glb)|[textures/dryad_albedo.png](textures/dryad_albedo.png)|10776|2.13|
|幽域追猎者|[models/gloom_stalker.glb](models/gloom_stalker.glb)|[textures/gloom_stalker_albedo.png](textures/gloom_stalker_albedo.png)|8928|1.79|
|魔契弩手|[models/pact_arbalest.glb](models/pact_arbalest.glb)|[textures/pact_arbalest_albedo.png](textures/pact_arbalest_albedo.png)|9984|2.03|
|海潮游侠|[models/tide_ranger.glb](models/tide_ranger.glb)|[textures/tide_ranger_albedo.png](textures/tide_ranger_albedo.png)|8808|1.86|
|野狼|[models/timber_wolf.glb](models/timber_wolf.glb)|[textures/timber_wolf_albedo.png](textures/timber_wolf_albedo.png)|5760|1.04|
|织网游侠|[models/webweaver_ranger.glb](models/webweaver_ranger.glb)|[textures/webweaver_ranger_albedo.png](textures/webweaver_ranger_albedo.png)|10008|1.81|
|狼王|[models/wolf_alpha.glb](models/wolf_alpha.glb)|[textures/wolf_alpha_albedo.png](textures/wolf_alpha_albedo.png)|12672|1.34|

## 查看与交接

[正面](previews/view0.png) · [前侧](previews/view25.png) · [侧面](previews/view90.png) · [后侧](previews/view148.png)

上排从左到右为织网游侠、海潮游侠、魔契弩手、幽域追猎者、丧钟审判官。下排为野狼、狼王、强盗劫掠者、强盗弓箭手、树妖。四足角色在前后视图中略转向，以便看清体长。预览使用 Blender 4.5 渲染，展板使用额外补光和底色自发光辅助展示。交付模型没有这些预览设置。

设定包有两版织网游侠，采用 fc353046 开头的图。缺少独立强盗弓箭手设定，按强盗劫掠者派系设计了兜帽、弓和箭袋。树妖按原画保留鹿身。

用 Python 按轮廓截面构网和投射 UV，经 Blender 导入、导出、渲染。使用技能 gltf-file-exchange 与 render-still-or-animation，对应 bpy.ops.import_scene.gltf、bpy.ops.export_scene.gltf、bpy.ops.render.render。已回读二进制网格及 PNG，未在 Godot 内做导入测试。

## 后续美术工作

适合战棋距离检查剪影和比例。网格含相交的服饰、身体与配件，投射 UV 有重叠，侧面和关节可见拉伸。面部和装备细节主要来自设定图，部分装备简化。单一粗糙度材质，没有独立金属度、粗糙度或法线贴图。近景或绑定前建议精修脸、手、装备和侧面，清理穿插，重新拓扑和展开独立 UV，再补绘材质。
