class_name EzQProjectile
extends Area2D


# 弹体结束时通知Player，当前行动可以继续结算。
signal finished


# 弹体飞行速度。
@export var speed: float = 700.0

# 最大飞行距离。
@export var max_distance: float = 900.0

# 命中伤害。
@export var damage: int = 5


@onready var visual: Polygon2D = $Visual


# 飞行方向。
var direction: Vector2 = Vector2.RIGHT

# 发射位置，用于计算已经飞行的距离。
var start_position: Vector2

# 防止一次弹体重复结束。
var has_finished: bool = false


func _ready() -> void:
	# 弹体放在碰撞层2。
	collision_layer = 2

	# 检测碰撞层1，目前敌人位于默认的碰撞层1。
	collision_mask = 1

	monitoring = true
	monitorable = true

	# 自动绘制一个向右的箭头形弹体。
	visual.polygon = PackedVector2Array(
		[
			Vector2(-20.0, -6.0),
			Vector2(18.0, -6.0),
			Vector2(28.0, 0.0),
			Vector2(18.0, 6.0),
			Vector2(-20.0, 6.0)
		]
	)

	visual.color = Color(
		0.3,
		0.85,
		1.0,
		1.0
	)

	# 连接Area2D的碰撞信号。
	area_entered.connect(
		_on_area_entered
	)


# Player创建弹体后调用这个函数。
func launch(
	spawn_position: Vector2,
	launch_direction: Vector2
) -> void:
	global_position = spawn_position

	if launch_direction.length() > 0.001:
		direction = launch_direction.normalized()
	else:
		direction = Vector2.RIGHT

	start_position = global_position

	# 让弹体图像朝向飞行方向。
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if has_finished:
		return

	global_position += (
		direction
		* speed
		* delta
	)

	var travelled_distance: float = (
		global_position.distance_to(start_position)
	)

	# 飞过最大距离但没有命中时消失。
	if travelled_distance >= max_distance:
		finish_projectile()


func _on_area_entered(area: Area2D) -> void:
	if has_finished:
		return

	# 只对拥有take_damage函数的对象造成伤害。
	if area.has_method("take_damage"):
		area.take_damage(damage)
		finish_projectile()


func finish_projectile() -> void:
	if has_finished:
		return

	has_finished = true
	finished.emit()
	queue_free()
