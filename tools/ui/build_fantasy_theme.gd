extends SceneTree
## Regenerates the shared UI theme and font resources.
##   godot --headless --script res://tools/ui/build_fantasy_theme.gd
## Edit the palette/metrics here, rerun, and commit the generated .tres files.
## Every game UI (menus, battle HUD, world HUD) should use this theme instead
## of per-scene overrides.

const OUT_THEME := "res://resources/ui/fantasy_theme.tres"
const OUT_FONT_BODY := "res://resources/ui/fonts/font_body.tres"
const OUT_FONT_DISPLAY := "res://resources/ui/fonts/font_display.tres"

const GOLD := Color("e8c877")
const GOLD_BRIGHT := Color("ffe9ad")
const GOLD_DIM := Color("8a6d3b")
const PARCHMENT := Color("e9dcc0")
const INK := Color(0.035, 0.04, 0.075)
const DISABLED := Color(0.55, 0.52, 0.47, 0.6)


func _initialize() -> void:
	var cjk: Font = load("res://art/ui/fonts/noto_serif_sc_semibold.woff2")
	var body := FontVariation.new()
	body.base_font = load("res://art/ui/fonts/noto_serif_sc_latin_semibold.woff2")
	body.fallbacks = [cjk]
	_save(body, OUT_FONT_BODY)
	var display := FontVariation.new()
	display.base_font = load("res://art/ui/fonts/cinzel_bold.woff2")
	display.fallbacks = [cjk]
	display.spacing_glyph = 4
	_save(display, OUT_FONT_DISPLAY)

	var theme := Theme.new()
	theme.default_font = body
	theme.default_font_size = 22

	# Labels. Variations: TitleLabel (game logo), HeaderLabel, HintLabel.
	theme.set_color("font_color", "Label", PARCHMENT)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	theme.set_constant("shadow_offset_y", "Label", 2)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font("font", "TitleLabel", display)
	theme.set_font_size("font_size", "TitleLabel", 104)
	theme.set_color("font_color", "TitleLabel", GOLD)
	theme.set_color("font_outline_color", "TitleLabel", Color(0.12, 0.07, 0.02, 0.9))
	theme.set_constant("outline_size", "TitleLabel", 10)
	theme.set_color("font_shadow_color", "TitleLabel", Color(0, 0, 0, 0.75))
	theme.set_constant("shadow_offset_y", "TitleLabel", 6)
	theme.set_constant("shadow_outline_size", "TitleLabel", 18)
	theme.set_type_variation("HeaderLabel", "Label")
	theme.set_font_size("font_size", "HeaderLabel", 34)
	theme.set_color("font_color", "HeaderLabel", GOLD)
	theme.set_type_variation("HintLabel", "Label")
	theme.set_font_size("font_size", "HintLabel", 16)
	theme.set_color("font_color", "HintLabel", Color(PARCHMENT, 0.55))

	# Buttons.
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, _box(Color(INK, 0.62), GOLD_DIM, 1))
		theme.set_stylebox("hover", type, _box(Color(0.20, 0.14, 0.05, 0.85), GOLD_BRIGHT, 2, 14))
		theme.set_stylebox("pressed", type, _box(Color(0.10, 0.07, 0.03, 0.95), GOLD, 2))
		theme.set_stylebox("disabled", type, _box(Color(INK, 0.4), Color(GOLD_DIM, 0.4), 1))
		theme.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), GOLD_BRIGHT, 2, 14))
		theme.set_color("font_color", type, PARCHMENT)
		theme.set_color("font_hover_color", type, GOLD_BRIGHT)
		theme.set_color("font_focus_color", type, GOLD_BRIGHT)
		theme.set_color("font_pressed_color", type, GOLD)
		theme.set_color("font_disabled_color", type, DISABLED)
		theme.set_font_size("font_size", type, 24)
	theme.set_type_variation("MainMenuButton", "Button")
	theme.set_font_size("font_size", "MainMenuButton", 30)

	# CheckButton keeps the default toggle icon; only the frame is restyled.
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	theme.set_color("font_color", "CheckButton", PARCHMENT)
	theme.set_color("font_hover_color", "CheckButton", GOLD_BRIGHT)
	theme.set_color("font_pressed_color", "CheckButton", PARCHMENT)
	theme.set_color("font_hover_pressed_color", "CheckButton", GOLD_BRIGHT)
	theme.set_color("font_focus_color", "CheckButton", GOLD_BRIGHT)

	# Panels and popups.
	var panel := _box(Color(INK, 0.94), GOLD_DIM, 2, 40, 6)
	panel.shadow_color = Color(0, 0, 0, 0.55)
	panel.set_content_margin_all(36)
	theme.set_stylebox("panel", "PanelContainer", panel)
	var popup := _box(Color(INK, 0.98), GOLD_DIM, 1)
	popup.set_content_margin_all(8)
	theme.set_stylebox("panel", "PopupMenu", popup)
	theme.set_stylebox("hover", "PopupMenu", _box(Color(0.20, 0.14, 0.05, 0.9), GOLD, 1))
	theme.set_color("font_color", "PopupMenu", PARCHMENT)
	theme.set_color("font_hover_color", "PopupMenu", GOLD_BRIGHT)
	theme.set_font_size("font_size", "PopupMenu", 22)
	theme.set_constant("v_separation", "PopupMenu", 10)

	# Slider.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.12, 0.12, 0.18)
	track.set_border_width_all(1)
	track.border_color = GOLD_DIM
	track.set_corner_radius_all(3)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(3)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)

	var separator := StyleBoxLine.new()
	separator.color = Color(GOLD_DIM, 0.8)
	separator.thickness = 1
	theme.set_stylebox("separator", "HSeparator", separator)

	_save(theme, OUT_THEME)
	print("build_fantasy_theme: wrote ", OUT_THEME)
	quit()


func _box(fill: Color, border: Color, border_width: int, glow: int = 0, radius: int = 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 28
	box.content_margin_right = 28
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	if glow > 0:
		box.shadow_color = Color(GOLD, 0.28)
		box.shadow_size = glow
	return box


func _save(resource: Resource, path: String) -> void:
	resource.take_over_path(path)
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("build_fantasy_theme: failed to save %s (%d)" % [path, error])
