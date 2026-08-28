class_name CardData
extends Resource


# 卡牌在大类上属于什么。
enum CardCategory {
	MOVEMENT,
	ATTACK,
	SKILL,
	DEFENSE,
	UTILITY
}


# 玩家使用卡牌时，需要怎样选择目标。
enum TargetingType {
	NONE,
	POSITION,
	UNIT,
	DIRECTION,
	AREA
}


# 这张卡牌最终调用哪一种通用效果。
enum EffectType {
	MOVE,
	LOCKED_ATTACK,
	PROJECTILE,
	SHIELD,
	HEAL,
	CUSTOM
}


# 普通牌占用行动槽，速攻牌在响应窗口使用。
enum TimingType {
	NORMAL,
	QUICK
}


@export_category("基本信息")

# 程序识别卡牌使用的唯一编号。
# 建议只使用小写英文和下划线。
@export var card_id: String = ""

# 显示在卡面上的名称。
@export var display_name: String = "未命名卡牌"

# 显示在卡面上的效果说明。
@export_multiline var description: String = ""

# 卡牌图标或卡面插图。
@export var icon: Texture2D

# 移动牌、攻击牌、技能牌等分类。
@export var category: CardCategory = CardCategory.SKILL


@export_category("使用规则")

# 单位目标、地面位置、方向等选目标方式。
@export var targeting_type: TargetingType = TargetingType.NONE

# 移动、锁定攻击、弹体或特殊效果。
@export var effect_type: EffectType = EffectType.CUSTOM

# 普通牌或速攻牌。
@export var timing_type: TimingType = TimingType.NORMAL

# 是否占用两张牌中的一个行动槽。
@export var consumes_action_slot: bool = true

# 临时卡牌可以保留多少个行动拍。
# 0表示不使用自动过期机制。
@export_range(0, 20, 1) var retain_beats: int = 0


@export_category("通用数值")

# 伤害数值。
@export_range(0, 999, 1) var damage: int = 0

# 治疗数值。
@export_range(0, 999, 1) var healing: int = 0

# 护盾数值。
@export_range(0, 999, 1) var shield: int = 0

# 攻击、施法或瞄准距离。
@export_range(0.0, 5000.0, 1.0) var range_distance: float = 0.0

# 移动牌或位移技能的距离。
@export_range(0.0, 5000.0, 1.0) var move_distance: float = 0.0


@export_category("弹体参数")

# 弹体类卡牌生成的场景。
@export var projectile_scene: PackedScene

# 2.5D/3D专用弹体；保留projectile_scene供稳定的旧2D流程使用。
@export var projectile_scene_3d: PackedScene

# 弹体飞行速度。
@export_range(0.0, 5000.0, 1.0) var projectile_speed: float = 0.0

# 弹体宽度，后面用于碰撞和瞄准提示。
@export_range(0.0, 500.0, 1.0) var projectile_width: float = 0.0


@export_category("特殊效果")

# 通用系统无法表达的卡牌，可以使用独立脚本。
@export var custom_effect_script: Script

# 给设计者看的备注，不显示在正式卡面上。
@export_multiline var designer_notes: String = ""
