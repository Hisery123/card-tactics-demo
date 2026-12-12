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
	CUSTOM,
	TELEPORT,
	# 职业 / 敌人专属能力：由 AbilitySystem 交给所属单位的 UnitKit 结算。
	ABILITY
}


# 普通牌占用行动槽，速攻牌在响应窗口使用。
enum TimingType {
	NORMAL,
	QUICK
}


# PRIMARY/INSTANT属于规划阶段；QUICK只属于未来Resolution ResponseWindow。
enum ActionTiming {
	PRIMARY,
	INSTANT,
	QUICK
}


# 3D执行阶段如何解释规划时冻结的目标意图。
enum CastTargetPolicy {
	UNIT_LOCK,
	DIRECTION,
	POSITION_CLAMPED,
	ABSOLUTE_WORLD_POINT
}


enum ControlEffect {
	NONE,
	SKIP_NEXT_COMMAND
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

# 当前2.5D正式使用的时间语义。保留timing_type供旧2D兼容。
@export var action_timing: ActionTiming = ActionTiming.PRIMARY

# 仅为3D执行语义提供明确策略；旧2D流程继续使用原有targeting_type。
@export var cast_target_policy: CastTargetPolicy = (
	CastTargetPolicy.ABSOLUTE_WORLD_POINT
)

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

# 1表示普通单弹体；大于1时按总扩散角均匀生成。
@export_range(1, 20, 1) var projectile_count: int = 1

@export_range(0.0, 180.0, 0.5) var spread_angle_total: float = 0.0

# 当前仅支持最小原型的“跳过下一个Command”，不是完整Status系统。
@export var control_effect: ControlEffect = ControlEffect.NONE

# 当前原型仅支持持续到本Action Beat结束的移动速度倍率。
# 1.0表示不施加Slow；完整Status系统未来再接管该字段。
@export_range(0.01, 1.0, 0.01) var slow_move_multiplier: float = 1.0


@export_category("能力牌 (ABILITY)")

# 使用后接下来多少个完整轮次不可再用（“休 N”）。0 表示无冷却。
@export_range(0, 9, 1) var cooldown_rounds: int = 0

# 能力牌的全部可调数值与形状参数（卡牌单位）。由 UnitKit 读取，
# 预览与结算共用同一份数据。键名见 docs/COMBAT_ABILITY_SYSTEM.md。
@export var ability_params: Dictionary = {}


@export_category("特殊效果")

# 通用系统无法表达的卡牌，可以使用独立脚本。
@export var custom_effect_script: Script

# 给设计者看的备注，不显示在正式卡面上。
@export_multiline var designer_notes: String = ""

@export_category("Presentation (3D only)")
@export var cast_vfx: StringName = &""
@export var projectile_vfx: StringName = &"magic_bolt"
@export var impact_vfx: StringName = &"hit_basic"
@export var ground_vfx: StringName = &""
@export var buff_vfx: StringName = &""