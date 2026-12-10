class_name CardFrameStyle
extends Resource
## Visual identity of one card archetype (movement, attack, control, ...).
## Purely presentational: gameplay never reads this.

@export var archetype_id: StringName
@export var display_name: String = "技能"
## Frame / header accent.
@export var accent: Color = Color("6f8fd8")
## Art panel radial gradient, centre to edge.
@export var art_inner: Color = Color("3a4f8f")
@export var art_outer: Color = Color("10142a")
## Used when a CardData has no icon of its own.
@export var default_icon: Texture2D

var _art_texture: GradientTexture2D


func get_art_texture() -> GradientTexture2D:
	if _art_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([art_inner.lightened(0.18), art_inner, art_outer])
		_art_texture = GradientTexture2D.new()
		_art_texture.gradient = gradient
		_art_texture.fill = GradientTexture2D.FILL_RADIAL
		_art_texture.fill_from = Vector2(0.5, 0.45)
		_art_texture.fill_to = Vector2(1.0, 1.05)
		_art_texture.width = 128
		_art_texture.height = 96
	return _art_texture
