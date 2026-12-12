# ASSET_REGISTRY

主要美术资产的登记表：在哪、怎么来的、做什么用、许可证状态、后续精修建议。
新增或替换资产时请同步更新本表。最后更新：2026-12-11（v0.6.0）。

**来源类别**

- **用户提供**：由项目所有者在本地制作或获取后放入仓库。外部许可证**未核实**的条目在商业发行前必须补齐来源与授权。
- **脚本生成**：由仓库内脚本生成，无外部输入，版权归项目所有，可随时重跑。
- **派生**：由脚本从“用户提供”的资产加工而来，许可证状态跟随原资产。
- **第三方开源**：附带许可证文件。

## 1. 角色

| 资产 | 路径 | 来源 / 生成方式 | 用途 | 许可证 | 精修建议 |
| --- | --- | --- | --- | --- | --- |
| Bard 模型（带骨骼，20 根骨头） | `art/characters/bard/bard_base_v01.glb` 及 3 张贴图 | 用户提供；Blender 5.2 导出，骨骼名 `CT_Bard_Rig_Prototype` | 两名英雄的基础模型 | 未核实 | 约 4.8 万面，偏高，可做 LOD；面部贴图较糊 |
| Bard 待机 / 行走动画 | 同上 GLB 内 `CT_Bard_Idle_v04`、`CT_Bard_Walk_v05` | 用户提供 | Idle、Walk | 同上 | 行走步幅偏大，可重调 |
| Bard 追加动画 | `art/characters/bard/bard_animations_v01.glb` | 脚本生成：`tools/blender/characters/build_character_animations.py`（只含骨架与动作） | Run、Attack、Cast、Hit、Death | 项目自有 | 关键帧姿势动画，无手指与武器轨迹；建议由动画师逐个替换同名动作 |
| 敌人模型（静态，无骨骼） | `art/characters/enemy/enemy_base_v01.glb` 及 3 张贴图 | 用户提供；Blender 4.3 导出 | 敌人基础模型与材质来源 | 未核实 | 约 3.5 万面 |
| 敌人模型（已绑定） | `art/characters/enemy/enemy_rigged_v01.glb` | 派生：同一脚本为原网格新建骨架（沿用 bard 的骨骼命名）、按身体分区计算蒙皮权重，并写入 7 个动作；不含贴图，运行时借用原 GLB 的材质 | 三种敌人的基础模型 | 跟随原模型 | 蒙皮是按距离自动计算的，肩部和髋部形变较粗；建议在 Blender 里手工修权重 |
| 角色装备（12 件） | `art/characters/gear/*.glb` | 脚本生成：`tools/blender/characters/build_character_gear.py` | 通过骨骼挂点区分角色：短剑、鲁特琴、法师帽、法杖、蓝斗篷、战斧、尖刺肩甲、弓、箭袋、灰披风、蛛网法杖、紫披肩 | 项目自有 | 低多边形顶点色风格，与写实贴图的角色本体有风格差；披风是刚体不会飘动 |
| 装备方案 | `resources/characters/loadouts/*.tres` | 手工配置（`CharacterLoadout`） | 每个角色的色调、体型缩放、装备挂点 | 项目自有 | 挂点位置是目测调的，可在编辑器里微调 |
| 角色变体场景 | `scenes/characters/variants/*_visual_3d.tscn` | 继承 `bard_visual_3d.tscn` / `enemy_visual_3d.tscn` + 装备方案 | 战斗与探索共用的角色外观 | 项目自有 | — |
| 头像 | `art/ui/portraits/*.png` | 脚本生成：`tools/ui/render_portrait.gd`（软件渲染角色变体场景） | HUD 队伍框与敌方面板 | 跟随所拍模型 | 可换成手绘立绘 |

**首批职业与森林敌人：forest_v1 角色（v0.8.0）**

| 资产 | 路径 | 来源 / 生成方式 | 用途 | 许可证 | 精修建议 |
| --- | --- | --- | --- | --- | --- |
| 十个静态角色模型（源） | `art/characters/forest_v1/source/`（models、textures、previews、README；带 `.gdignore`） | 用户提供，Codex 制作：按设定图用 Python 截面构网、投射 UV，Blender 导出 | 绑定的输入，不直接进游戏 | 项目自有（用户提供，设定图来源未核实） | 见源包 README：侧面 UV 拉伸、部件穿插、单一粗糙度，近景需重拓扑与重绘 |
| 十个绑定角色 | `art/characters/forest_v1/<名字>.glb` | 脚本生成：`tools/blender/characters/build_forest_characters.py`（焊接顶点、按部件测量关节与蒙皮、写入动作） | 五职业与五森林敌人的游戏内模型 | 跟随源模型 | 蒙皮是规则生成的线性混合，关节大角度弯曲有塌陷；可在 Blender 里手修权重后导出覆盖 |
| 角色动作 | 内嵌于上述 GLB；姿势表 `tools/blender/characters/forest_poses.py` | 程序关键帧；人形复用项目原有的行走 / 奔跑 / 受击 / 死亡姿势 | 七种基础状态 + 各自的特色动作（共 16 种动作名） | 项目自有 | 建议由动画师替换同名动作；弓弦、手指、面部无动画 |
| 角色场景 | `scenes/characters/forest/*_visual_3d.tscn` | 手工配置（`CharacterVisual3D`，放大 1.167，`fill_light` 0.45） | 战斗单位外观 | 项目自有 | — |
| 头像（10 张） | `art/ui/portraits/forest/*.png` | 脚本生成：`tools/ui/render_portrait.gd` | 队伍框与敌方面板 | 跟随模型 | 可换手绘立绘 |
| 专属牌图标 | 复用 `art/ui/icons/card_*.svg` | 按牌的类型自动指定 | 44 张能力牌的卡面 | 项目自有 | 每张牌需要独立图标 |
| 场地物与范围预警 | `scripts/combat/shape_visual_3d.gd` | 运行时生成的地面色块、描边与文字 | 钉、退标、钟带、绳圈、捕兽夹、树苗、暗箭扇区、瞄准预览 | 项目自有 | 换成贴花或粒子特效 |
| 职业 / 敌人数据 | `data/combat/forest_v01.json` → `resources/combat/**` | 手写数值表，由 `tools/combat/build_combat_data.sh` 生成资源 | 面板、专属牌、遭遇编组、技能动作映射 | 项目自有 | 数值为 V0.1，待试玩后调整 |

| 单位 | 模型 | 骨骼 | 手持物 |
| --- | --- | --- | --- |
| 织网游侠 | webweaver_ranger | 人形 | 左手弓 |
| 海潮游侠 | tide_ranger | 人形 | 左手弓 |
| 魔契弩手 | pact_arbalest | 人形 | 左手弩 |
| 幽域追猎者 | gloom_stalker | 人形 | 左手弓 |
| 丧钟审判官 | deathknell_inquisitor | 人形 | 无 |
| 强盗劫掠者 | bandit_raider | 人形 | 右手斧、左臂盾 |
| 强盗弓箭手 | bandit_archer | 人形 | 左手弓 |
| 野狼 | timber_wolf | 四足 | — |
| 狼王 | wolf_alpha | 四足（与野狼共用） | — |
| 树妖 | dryad | 四足下身 + 人形上身 | 右手长杖 |

**角色一览**

| 单位 | 基础模型 | 区分方式 |
| --- | --- | --- |
| 艾琳（英雄 1） | Bard | 原色、右手短剑、背后鲁特琴 |
| 罗文（英雄 2） | Bard | 偏冷色调、蓝色尖顶法师帽、蓝斗篷、发光法杖 |
| 裂牙掠夺者（近战） | 敌人 | 绿色调、体型放大、双刃战斧、两侧尖刺肩甲 |
| 灰羽射手（远程） | 敌人 | 浅灰色调、体型缩小、左手长弓、背后箭袋、灰披风 |
| 织网术士（控制） | 敌人 | 紫色调、蛛网法杖（紫色发光）、紫披肩 |

## 2. 环境

| 资产 | 路径 | 来源 / 生成方式 | 用途 | 许可证 | 精修建议 |
| --- | --- | --- | --- | --- | --- |
| 环境模块（45 个） | `art/environments/kit/models/{forest,camp,props,mine}/*.glb`、`kit_manifest.json` | 脚本生成：`tools/blender/environment/build_environment_kit.py` | 树、营地设施、宝箱、矿脉、矿洞入口、水晶、石柱等 | 项目自有 | 每个 40–700 面，低于规范目标；优先精修松树、阔叶树、商人摊位、矿洞入口 |
| 模块封装场景与道具定义 | `scenes/environment/kit/**`、`resources/environment/kit/**` | 脚本生成：`tools/world/build_kit_scenes.gd` | 碰撞代理、灯光、光晕；`TerrainPropDefinition` | 项目自有 | — |
| 灌木 A / B | `art/environments/forest/models/bushes/` | 用户提供（见 `ASSET_PROVENANCE.md`） | 森林装饰 | **未核实** | 质量合格，保留 |
| 岩石 A / B | `art/environments/forest/models/rocks/` | 用户提供（同上） | 山崖与空地装饰 | **未核实** | 贴图单张近 20 MB，建议压缩；岩石 B 原点偏移（已在封装场景归中） |
| “树” A / B | `art/environments/forest/models/trees/` | 用户提供（同上） | **未使用**：内容是一堆小球而不是树 | 未核实 | 可删除或用正确的源模型重新导出 |
| 地表贴图（9 套） | `art/environments/terrain_textures/` | 脚本生成：`tools/art/generate_terrain_textures.py` | 草、泥、石板路、石地、岩壁及矿洞冷色版 | 项目自有 | 程序噪声风格，可换成手绘可平铺贴图 |
| 原型地表贴图（SVG） | `art/environments/terrain_kit/textures/` | 用户提供 | 仅旧演示场景与共用的金属度 / AO 占位图 | 项目自有 | 可在旧场景退役后移除 |
| 原型地形块 | `art/environments/terrain_kit/models/` | 脚本生成：`tools/blender/terrain/generate_terrain_kit.py` | 旧的 Scene Tile 渲染模式 | 项目自有 | 当前地图不使用 |
| 旧战场地面与地块 | `art/environments/battlefield/` | 用户提供（含 `hi3d_*` AI 生成模型） | 仅独立沙盒战场 `battlefield_25d.tscn` 的棋盘地面 | 未核实 | 正式流程已不使用，可考虑移除以减小包体 |
| 地图数据 | `resources/world/maps/*` | 脚本生成：`tools/world/build_world_maps.py` | 迷雾荒野、废弃矿洞的地形与装饰摆放 | 项目自有 | 正式生产应改为编辑器内刷子 |

## 3. UI 与特效

| 资产 | 路径 | 来源 / 生成方式 | 用途 | 许可证 | 精修建议 |
| --- | --- | --- | --- | --- | --- |
| 字体 Cinzel | `art/ui/fonts/cinzel_bold.woff2` | 第三方开源（fontsource） | 标题拉丁文 | SIL OFL 1.1，许可文件同目录 | — |
| 字体 Noto Serif SC | `art/ui/fonts/noto_serif_sc_*.woff2` | 第三方开源（fontsource） | 正文与中文 | SIL OFL 1.1，许可文件同目录 | — |
| 图标（20 个） | `art/ui/icons/*.svg` | 脚本生成：`tools/ui/generate_icons.py` | 卡牌插画、资源、状态、提示 | 项目自有 | 卡牌可换成手绘插画 |
| UI 主题 | `resources/ui/fantasy_theme.tres` | 脚本生成：`tools/ui/build_fantasy_theme.gd` | 全部界面 | 项目自有 | — |
| 主菜单背景 | `shaders/ui/menu_backdrop.gdshader` | 手写着色器 | 主菜单 | 项目自有 | 可换成主视觉图 |
| VFX 定义与着色器 | `resources/vfx/library.tres`、`scenes/vfx/`、`shaders/vfx_*.gdshader` | 用户提供（见 `docs/VFX_SYSTEM.md`） | 技能特效 | 项目自有 | — |
| 项目图标 | `icon.svg` | Godot 默认图标 | 窗口与任务栏图标 | Godot 引擎自带（MIT / CC BY 3.0） | 发行前换成游戏自己的图标 |

## 4. 音频

全部音频由 `tools/audio/generate_audio.py` 用代码合成（振荡器、噪声、包络、卷积混响），没有使用任何采样或第三方素材，
版权归项目自有，可商用。重新生成：`~/.local/share/card-tactics-tools/blender-venv/bin/python tools/audio/generate_audio.py`。
游戏通过 `resources/audio/audio_library.tres` 里的标识符引用音频，替换某个声音只需覆盖同名文件或改这张表。

| 资产 | 路径 | 用途 | 许可证 | 精修建议 |
| --- | --- | --- | --- | --- |
| 主菜单音乐 | `audio/music/music_menu.ogg`（58 秒循环） | 主菜单、通关界面 | 项目自有（脚本合成） | 合成器音色，建议请作曲者重做 |
| 森林探索音乐 | `audio/music/music_forest.ogg`（63 秒循环） | 迷雾荒野探索 | 同上 | 同上 |
| 战斗音乐 | `audio/music/music_battle.ogg`（28 秒循环） | 全部战斗 | 同上 | 循环较短，长时间战斗会重复 |
| 地牢音乐 | `audio/music/music_dungeon.ogg`（53 秒循环） | 废弃矿洞探索 | 同上 | 同上 |
| 结算短乐 | `audio/music/stinger_victory.ogg`、`stinger_defeat.ogg`、`stinger_demo_complete.ogg` | 战斗胜利、失败、Demo 通关 | 同上 | — |
| 森林环境音 | `audio/ambience/ambience_forest.ogg` | 风声、树叶、鸟鸣 | 同上 | 鸟鸣是合成的，可换实录 |
| 矿洞环境音 | `audio/ambience/ambience_cave.ogg` | 低频轰鸣、滴水 | 同上 | — |
| 战斗音效 | `audio/sfx/attack_swing`、`bow_shot`、`magic_cast`、`hit_impact`、`hurt`、`death`、`blink`、`status_apply`、`round_start`（`.wav`） | 普通攻击、射击、施法、命中、受击、死亡、闪现、状态、开始结算 | 同上 | 合成音效偏“电子”，可逐个替换 |
| 界面音效 | `audio/sfx/ui_click`、`ui_back`、`ui_deny`、`card_select`、`card_place`、`card_cancel`、`objective`（`.wav`） | 按钮、卡牌选择 / 放入 / 撤回、目标更新、错误提示 | 同上 | — |
| 交互音效 | `audio/sfx/chest_open`、`ore_mine`、`teleport`、`coin`、`interact`、`footstep`（`.wav`） | 宝箱、采矿、传送、购买、通用互动、脚步 | 同上 | 脚步声只有一种 |

**注意**：以上音频只做过数值检查（无削波、无 NaN、循环首尾衔接），**没有经过人耳试听**，音乐性和音量平衡需要人工验收。

## 5. 参考资料（未入库）

用户在对话中提供过若干美术参考图（森林营地、水晶矿洞、矿洞入口、森林地图、蓝袍法师、兽人战士）。它们来源与版权不明，
只作为风格方向使用，**没有**放进仓库，也没有被用作贴图或模型来源。

## 6. 待办汇总

1. 补齐所有“未核实”条目的来源与授权（bard、敌人、灌木、岩石、旧战场资产）。
2. 人工精修优先级：敌人蒙皮权重 → 角色动作 → 英雄 2 的专属模型 → 环境里的树与建筑。
3. 清理未使用资产（错误的“树”、旧战场地块）以减小试玩包体积。
4. 音频全部需要人耳验收；音乐建议由作曲者替换。
