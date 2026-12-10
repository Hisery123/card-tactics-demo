# 第一批 3D VFX

## 接入与规则边界

战斗场景内的 `VFXManager` 监听 resolver 的 `presentation_requested`。
普通攻击仅在原攻击窗口确认触发后播放；伤害依旧由 BattleManager 在拍末统一结算。
弹体每次真实接触发送 `projectile_contact`，显示命中效果；原有目标去重后发送
`impact_feedback`，显示受击闪光和状态提示。去重、伤害、减速、控制规则不变。

万箭齐发仍生成 5 个真实弹体。瞄准提示按卡牌距离、宽度、数量和扩散角生成
5 条半透明胶囊形弹道投影，空隙不填充。它表示弹体覆盖路径，不承诺沿途所有单位
都会受伤：实际命中仍取决于单位碰撞体、移动和前方单位拦截。当前没有圆形 AoE 伤害技能。

## 给卡牌配置效果

在 CardData 的 Presentation 分类配置 ID：

| 字段 | 用途 | 示例 |
|---|---|---|
| cast_vfx | 攻击挥击、发射或闪现起点 | slash_basic / cast_magic / blink_depart |
| projectile_vfx | 资源库中的独立弹体外观 Scene | arrow / magic_bolt |
| impact_vfx | 弹体接触、普通攻击命中或闪现终点 | hit_basic / hit_magic / blink_arrive |
| ground_vfx | 弹体施法时的脚下效果；不产生伤害范围 | impact_ring |
| buff_vfx | 去重后的命中状态提示 | debuff_basic |

效果库：`resources/vfx/library.tres`。`blink_out` / `blink_in` 旧 ID 保留别名，
新卡使用 `blink_depart` / `blink_arrive`；别名不复制资源。

添加普通效果：向 effects 数组添加 VFXDefinition，配置颜色、尺寸、寿命和粒子数量。
正式美术可填入自定义 Scene：根节点必须是 Node3D，提供 `play(definition)`。
添加弹体外观：将独立 Scene 注册到 projectiles 字典；无需修改 Combat。
现有 arrow / magic_bolt Scene 都有 Visual 和 Trail 节点。
在 Visual 下放入正式 Mesh/Sprite3D 后，程序化箭体/核心不再生成，拖尾继续工作。
需要粒子时可直接在外观 Scene 内添加 one-shot 粒子，随弹体销毁。
Impact ID 由 CardData 持有，避免在物理弹体和外观 Scene 中重复维护。

通用效果调用（位置使用世界坐标）：

```gdscript
vfx.spawn(&"hit_basic", target.global_position)
vfx.spawn(&"heal_basic", vfx.ground_position(target.global_position))
vfx.spawn(&"buff_basic", vfx.ground_position(target.global_position))
```

治疗效果也会响应现有 health_changed 的正向变化；这不新增治疗卡牌或治疗规则。
Buff/Debuff 是短暂提示，不承担状态寿命和持续特效。

## 生命周期与性能

- 默认最多 64 个管理器直属效果/数字节点；超限丢弃新表现，不影响 Combat。
- 效果自动回收，自定义 Scene 也有管理器寿命兜底。
- 弹体外观随物理弹体回收，不计入上述 64 个瞬时效果上限。
- 使用 preload、短寿命 CPU 粒子、少量 Mesh 和透明材质，无新增实时灯光或对象池。
- Trail 的 ImmediateMesh 生成填充三角形带，是 PLAYER_VFX，不是 Debug Line。
- 程序化外观用于当前 Demo，正式美术沿 Scene/Resource 边界替换。

## 本轮验证边界

仅做资源路径、ID/Scene 引用和 diff 静态检查；本轮未启动游戏或执行视觉验收。
斩击、拖尾、遮挡、闪现亮度以及五条弹道请在 Godot 中手动检查。
`scenes/vfx/vfx_gallery.tscn` 为独立查看效果用的场景，不接入战斗。
上一轮留下的 capture/regression 工具本轮未运行。
