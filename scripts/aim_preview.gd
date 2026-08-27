class_name CardAimPreview
extends Control


var aim_state: Dictionary = {
	"active": false
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_aim_state(new_state: Dictionary) -> void:
	aim_state = new_state.duplicate(true)
	queue_redraw()


func clear_aim_state() -> void:
	aim_state = {
		"active": false
	}
	queue_redraw()


func _draw() -> void:
	if not bool(aim_state.get("active", false)):
		return

	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.38

	# 半透明仪表盘底。
	draw_rect(
		Rect2(Vector2.ZERO, size),
		Color(0.03, 0.05, 0.08, 0.70),
		true
	)

	# 技能范围圆。
	draw_arc(
		center,
		radius,
		0.0,
		TAU,
		64,
		Color(0.70, 0.88, 1.0, 0.95),
		2.0,
		true
	)

	# 玩家/施法原点。
	draw_circle(
		center,
		4.0,
		Color.WHITE
	)

	var targeting_type: int = int(
		aim_state.get("targeting_type", -1)
	)

	var normalized_offset: Vector2 = aim_state.get(
		"normalized_offset",
		Vector2.ZERO
	)

	var direction: Vector2 = aim_state.get(
		"direction",
		Vector2.RIGHT
	)

	var in_range: bool = bool(
		aim_state.get("in_range", true)
	)

	var point: Vector2 = (
		center + normalized_offset * radius
	)

	# POSITION / UNIT / AREA：显示当前位置映射。
	if (
		targeting_type == CardData.TargetingType.POSITION
		or targeting_type == CardData.TargetingType.UNIT
		or targeting_type == CardData.TargetingType.AREA
	):
		draw_line(
			center,
			point,
			Color(0.75, 0.88, 1.0, 0.85),
			2.0,
			true
		)

		if in_range:
			draw_circle(
				point,
				5.0,
				Color(0.35, 1.0, 0.55, 1.0)
			)
		else:
			# 超出范围时，点被压在圆周边缘并画成空心。
			draw_circle(
				point,
				6.0,
				Color(1.0, 0.45, 0.35, 1.0),
				false,
				2.0,
				true
			)

		if targeting_type == CardData.TargetingType.AREA:
			draw_circle(
				point,
				maxf(7.0, radius * 0.18),
				Color(1.0, 0.72, 0.30, 0.80),
				false,
				2.0,
				true
			)

	# DIRECTION：显示方向箭头。
	elif targeting_type == CardData.TargetingType.DIRECTION:
		var safe_direction: Vector2 = direction.normalized()

		if safe_direction.length() <= 0.001:
			safe_direction = Vector2.RIGHT

		var end_point: Vector2 = (
			center + safe_direction * radius
		)

		draw_line(
			center,
			end_point,
			Color(0.35, 0.90, 1.0, 1.0),
			3.0,
			true
		)

		var side: Vector2 = safe_direction.orthogonal()
		var arrow_back: Vector2 = (
			end_point - safe_direction * 10.0
		)

		var arrow_points := PackedVector2Array(
			[
				end_point,
				arrow_back + side * 5.0,
				arrow_back - side * 5.0
			]
		)

		draw_colored_polygon(
			arrow_points,
			Color(0.35, 0.90, 1.0, 1.0)
		)
