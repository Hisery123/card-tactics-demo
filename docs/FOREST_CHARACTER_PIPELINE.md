# forest_v1 角色：绑定、动画与接入说明

十个角色（五职业、五森林敌人）的模型来自 `art/characters/forest_v1/source/`（Codex 制作的静态模型包，原样入库，带 `.gdignore` 不参与导入）。
本文说明它们怎样变成游戏里会动的角色，以及以后怎样修改。

## 1. 一条命令重建全部

```bash
blender --background --python tools/blender/characters/build_forest_characters.py          # 全部十个
blender --background --python tools/blender/characters/build_forest_characters.py -- dryad  # 只重建一个
godot --headless --import
godot --headless --script res://tools/characters/check_forest_characters.gd                 # 255 项无头检查
```

输出：`art/characters/forest_v1/<名字>.glb`（带骨骼、蒙皮、全部动作与内嵌贴图）和 `rig_report.json`（测得的关节位置、每个部件归到哪根骨头）。
源模型从不被修改。

## 2. 源模型的情况与做了哪些修复

- 每个模型是一张 2K 底色贴图 + 一个网格，约 0.6–1.3 万三角面，Y 向上、脚底在原点、正面朝 +Z、按米计，与项目基准一致，**不需要调整朝向和比例**。游戏里统一放大 1.167 倍，与原有角色同高。
- 网格是“三角面汤”（每个面三个独立顶点）。构建时**焊接顶点**（顶点数降到约六分之一）、重算法线、按 55° 自动平滑。造型和贴图坐标不变。
- 模型由几十个互相穿插的独立部件拼成（手臂筒、靴子、躯干、腰带、护甲、武器……），没有做重新拓扑。这一点反而被蒙皮利用（见下）。
- 源包 README 写明“未在 Godot 内做导入测试”；本次已在 Godot 4.7 实际导入并运行。
- 没有改动的缺陷：投射 UV 的侧面拉伸、服饰与身体的静态穿插、单一粗糙度材质。这些属于美术精修范围。

## 3. 骨骼

| 类型 | 角色 | 骨骼 |
| --- | --- | --- |
| 人形（22 根） | 织网游侠、海潮游侠、魔契弩手、幽域追猎者、丧钟审判官、强盗劫掠者、强盗弓箭手 | 与项目原有角色同名：root、pelvis、spine、chest、neck、head、clavicle / upper_arm / forearm / hand（左右）、thigh / shin / foot（左右），另加 `weapon.L` / `weapon.R`（手持物） |
| 四足（20 根） | 野狼、狼王 | root、q_hips、q_spine、q_chest、q_neck、q_head、tail、tail_tip、front / hind 的 upper / lower / paw（左右） |
| 树妖（31 根） | 树妖 | 四足下身（无颈、头、尾）+ 人形上身（pelvis 接在 q_chest 上），骨骼名分别与上面两套相同 |

关节位置不是手填的，而是从部件量出来的（手臂筒的上端是肩、下端是指尖，靴筒上沿是膝……），所以七个人形共用同一段代码，换模型不用改数字。

## 4. 蒙皮

- **大件按骨链逐顶点混合**：手臂筒（上臂 / 前臂 / 手）、靴子（小腿 / 脚）、裤子与裙摆（骨盆 / 大腿 / 小腿，按左右分）、躯干筒（骨盆 / 脊柱 / 胸 / 颈）、长袍（上半随躯干、下半 60% 随腿）、狼的躯干、头颈、尾巴、四条腿。
- **小件整体跟一根骨头**：腰带、护臂、护肩（一半跟锁骨一半跟上臂）、箭袋、披风、手指、耳朵、鬃毛……刚性跟随，不会被拉伸。
- **手持物**（弓、弩、斧、盾、长杖）跟 `weapon.L/R`，这根骨头的支点在掌心。拉弓时前臂抬平，`weapon.L` 反向转回去，弓保持竖直。

每个部件的归属写在 `rig_report.json` 的 `parts` 里，查错时先看它。规则在 `rig_human` / `rig_wolf` / `rig_dryad` / `skin_upper_body` 四个函数里。

## 5. 动作

姿势表在 `tools/blender/characters/forest_poses.py`：每个动作是若干关键帧，每帧写“哪根骨头绕角色空间哪个轴转多少度”。人形的 Walk / Run / Hit / Death 等直接复用项目原有的姿势表（`build_character_animations.py`）。

| 角色 | 七种基础动作 | 特色动作 |
| --- | --- | --- |
| 五名持弓 / 弩者（四职业 + 强盗弓箭手） | Idle、Walk、Run、Attack（拉弓放箭）、Cast（单手施法）、Hit、Death | PowerShot 强弓、Volley 仰射连发、Charge 蓄势、Guard 格挡、Place 蹲身布置 |
| 丧钟审判官 | 同上，Attack 为单手推出法术，Cast 为双手施法 | Toll 举臂敲钟、Guard、Place |
| 强盗劫掠者 | 同上，Attack 为挥砍 | Sweep 横扫、Chop 竖劈、Throw 投掷、Guard |
| 野狼、狼王 | Idle、Walk（对角小跑）、Run（奔袭）、Attack（扑咬）、Cast（仰头嚎叫）、Hit、Death（侧倒） | Pounce 飞扑、Rend 前爪撕裂 |
| 树妖 | 四足步态 + 上身动作；Attack 为持杖前刺 | Throw 投矛、Root 人立踏击 |

## 6. 游戏内接入

- 角色场景：`scenes/characters/forest/<名字>_visual_3d.tscn`，根节点是通用的 `CharacterVisual3D`，`fill_light = 0.45`（用自身底色给背光面补一点亮度，战斗镜头下不至于成剪影）。
- 职业 / 敌人定义里的 `visual` 与 `portrait` 在 `data/combat/forest_v01.json`；改完运行 `tools/combat/build_combat_data.sh`。
- **技能动作**：每张能力牌的 `params.animation` 写动作名（`none` 表示位移类牌不打断跑步动画）。劫掠三式每一式有自己的 `animation`；暗箭首轮用 `charge_animation`。施放时 `AbilitySystem` 把动作名放进指令的 `extra_data.animation`，`CombatAnimationDirector` 调 `CharacterVisual3D.play_action()` 播放；模型没有这个动作时退回通用 Cast。
- 这一层只负责表现：战斗判定、数值、技能逻辑、行动拍时序都没有改动（全部战斗测试原样通过）。
- 头像：`art/ui/portraits/forest/*.png`，由 `tools/ui/render_portrait.gd` 渲染。

## 7. 检查与预览工具

| 用途 | 命令 |
| --- | --- |
| 无头检查（骨骼、蒙皮、贴图、七种状态、牌面动作是否都存在、尺寸、朝向） | `godot --headless --script res://tools/characters/check_forest_characters.gd` |
| 姿势图（每个动作取几帧，战斗镜头角度） | `tools/characters/forest_pose_sheet.sh <目录> [名字…]`；特写：第二个参数写 `closeup:Attack@0.46,Run@0.0` |
| 动作展示视频（MP4 + GIF） | `bash tools/characters/record_forest_showcase.sh <目录>`，或在编辑器里运行 `scenes/characters/forest_character_showcase.tscn` |
| 实战截图（三组对战，结算过程中抓帧） | `tools/characters/screenshot_forest_battle.sh <目录>` |

## 8. 想改什么，去哪里改

- **某个动作不好看**：改 `forest_poses.py` 里对应的关键帧，重建。也可以在 Blender 里手调后导出同名动作替换。
- **某个部件跟错了骨头**：看 `rig_report.json` 找到它，在 `skin_upper_body` 等函数里加规则。
- **换一版模型**：把新的静态 GLB 放进 `source/models/` 同名覆盖，重建；只要仍是“分件拼装、手臂下垂”的结构就能直接用。
- **新角色**：在 `CHARACTERS` 里登记类型，建角色场景，在数据表里指向它。

## 9. 已知不足

- 动作是程序关键帧，不是动画师手调或动捕：重心转移、跟随与缓动较生硬，近看明显；战斗镜头距离下可读。
- 肘、膝、肩只有两根骨头的线性混合，大角度弯曲时有体积塌陷；长袍和裙摆会与腿轻微穿插。
- 手指、面部没有骨骼；弓弦不会被拉开；投掷动作里武器不离手（斧、矛由弹道特效表现）。
- 树妖的两条辫子跟随胸部而不是头部，转头时不跟。
- 只在软件渲染下看过画面，没有在真实显卡和真人操作下验收。
