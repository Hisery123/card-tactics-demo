class_name CameraController25D
extends Node3D

## MOBA/RTS camera layer. This script only moves its CameraRig and Camera3D;
## combatants, targeting, and gameplay remain owned by their existing systems.

@export_category("References")
@export var camera_path: NodePath = NodePath("Camera3D")
@export var focus_provider_path: NodePath
@export var focus_provider_method: StringName = &"get_selected_human_combatant"

@export_category("Edge Scrolling")
@export var edge_scroll_enabled: bool = true
@export_range(1.0, 200.0, 1.0) var edge_margin_px: float = 20.0
@export_range(0.1, 50.0, 0.1) var edge_scroll_speed: float = 9.0

@export_category("Drag Pan")
@export_range(0.001, 0.2, 0.001) var drag_pan_speed: float = 0.025

@export_category("Zoom")
@export_range(0.1, 10.0, 0.1) var zoom_speed: float = 2.5
@export_range(0.1, 50.0, 0.1) var min_zoom: float = 10.0
@export_range(0.1, 100.0, 0.1) var max_zoom: float = 28.0
@export_range(0.1, 30.0, 0.1) var zoom_smoothing: float = 12.0

@export_category("Pan Smoothing")
@export_range(0.1, 30.0, 0.1) var pan_smoothing: float = 14.0

@export_category("Map Bounds")
@export var camera_min_x: float = -12.0
@export var camera_max_x: float = 12.0
@export var camera_min_z: float = -8.0
@export var camera_max_z: float = 8.0

@onready var camera: Camera3D = get_node(camera_path)

var _target_rig_position: Vector3
var _zoom_direction: Vector3
var _target_zoom: float
var _middle_dragging: bool = false


func _ready() -> void:
	_target_rig_position = position
	_zoom_direction = camera.position.normalized()
	if _zoom_direction.is_zero_approx():
		_zoom_direction = Vector3(0.0, 0.7, 0.7).normalized()
	_target_zoom = clampf(camera.position.length(), min_zoom, max_zoom)
	camera.position = _zoom_direction * _target_zoom


func _process(delta: float) -> void:
	# An inactive camera (for example the embedded world-combat session before
	# it becomes current) must not consume or react to camera input.
	if not camera.current:
		_middle_dragging = false
		return

	if _middle_dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		_middle_dragging = false

	if Input.is_action_just_pressed(&"camera_focus_selected"):
		focus_selected()

	_apply_edge_scroll(delta)
	_clamp_target_position()

	var pan_weight := 1.0 - exp(-pan_smoothing * delta)
	position.x = lerpf(position.x, _target_rig_position.x, pan_weight)
	position.z = lerpf(position.z, _target_rig_position.z, pan_weight)

	var zoom_weight := 1.0 - exp(-zoom_smoothing * delta)
	var current_zoom := camera.position.length()
	var smoothed_zoom := lerpf(current_zoom, _target_zoom, zoom_weight)
	camera.position = _zoom_direction * smoothed_zoom


func _unhandled_input(event: InputEvent) -> void:
	if not camera.current:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed and _is_pointer_over_interactive_ui():
				return
			_middle_dragging = event.pressed
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if _is_pointer_over_interactive_ui():
				return
			_set_zoom_target(_target_zoom - zoom_speed)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if _is_pointer_over_interactive_ui():
				return
			_set_zoom_target(_target_zoom + zoom_speed)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion and _middle_dragging:
		_apply_drag_pan(event.relative)
		get_viewport().set_input_as_handled()


func focus_selected() -> bool:
	var target := _get_focus_target()
	if target == null:
		return false
	var rig_space := get_parent() as Node3D
	if rig_space == null:
		return false
	var local_target: Vector3 = rig_space.to_local(target.global_position)
	_target_rig_position.x = local_target.x
	_target_rig_position.z = local_target.z
	_clamp_target_position()
	return true


func _apply_edge_scroll(delta: float) -> void:
	if not edge_scroll_enabled:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var mouse_position := get_viewport().get_mouse_position()
	if (
		mouse_position.x < 0.0
		or mouse_position.y < 0.0
		or mouse_position.x > viewport_size.x
		or mouse_position.y > viewport_size.y
	):
		return

	var screen_direction := Vector2.ZERO
	if mouse_position.x <= edge_margin_px:
		screen_direction.x -= 1.0
	elif mouse_position.x >= viewport_size.x - edge_margin_px:
		screen_direction.x += 1.0
	if mouse_position.y <= edge_margin_px:
		screen_direction.y += 1.0
	elif mouse_position.y >= viewport_size.y - edge_margin_px:
		screen_direction.y -= 1.0
	if screen_direction.is_zero_approx():
		return

	screen_direction = screen_direction.normalized()
	var basis_vectors := _get_horizontal_camera_basis()
	var right: Vector3 = basis_vectors[0]
	var forward: Vector3 = basis_vectors[1]
	var world_direction := (
		right * screen_direction.x
		+ forward * screen_direction.y
	).normalized()
	_target_rig_position += world_direction * edge_scroll_speed * delta


func _apply_drag_pan(relative_motion: Vector2) -> void:
	var basis_vectors := _get_horizontal_camera_basis()
	var right: Vector3 = basis_vectors[0]
	var forward: Vector3 = basis_vectors[1]
	# Grab-the-map convention: dragging the mouse right moves the camera left;
	# dragging upward moves the camera backward.
	var zoom_scale := _target_zoom / maxf(min_zoom, 0.001)
	_target_rig_position += (
		-right * relative_motion.x
		+ forward * relative_motion.y
	) * drag_pan_speed * zoom_scale
	_clamp_target_position()


func _get_horizontal_camera_basis() -> Array[Vector3]:
	var right := Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z)
	var forward_basis := -camera.global_basis.z
	var forward := Vector3(forward_basis.x, 0.0, forward_basis.z)
	if right.length_squared() <= 0.000001:
		right = Vector3.RIGHT
	if forward.length_squared() <= 0.000001:
		forward = Vector3.FORWARD
	return [right.normalized(), forward.normalized()]


func _set_zoom_target(value: float) -> void:
	_target_zoom = clampf(value, min_zoom, max_zoom)


func _clamp_target_position() -> void:
	_target_rig_position.x = clampf(
		_target_rig_position.x,
		minf(camera_min_x, camera_max_x),
		maxf(camera_min_x, camera_max_x)
	)
	_target_rig_position.z = clampf(
		_target_rig_position.z,
		minf(camera_min_z, camera_max_z),
		maxf(camera_min_z, camera_max_z)
	)


func _get_focus_target() -> Node3D:
	if focus_provider_path.is_empty():
		return null
	var provider := get_node_or_null(focus_provider_path)
	if provider == null or not provider.has_method(focus_provider_method):
		return null
	return provider.call(focus_provider_method) as Node3D


func _is_pointer_over_interactive_ui() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return hovered != null and hovered.mouse_filter != Control.MOUSE_FILTER_IGNORE
