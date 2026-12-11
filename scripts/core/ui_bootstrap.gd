extends Node
## Applies the shared UI theme at runtime (autoload `UIBootstrap`).
##
## The theme used to be the `gui/theme/custom` project setting, but that made
## the editor load it (and its fonts) before the very first import had produced
## them, printing font errors on a fresh clone. Autoloads do not run during
## `--import` / export, so applying the theme here avoids that.

const THEME_PATH := "res://resources/ui/fantasy_theme.tres"


func _enter_tree() -> void:
	var theme := load(THEME_PATH) as Theme
	if theme == null:
		push_warning("UIBootstrap: could not load %s" % THEME_PATH)
		return
	get_tree().root.theme = theme
	# Label3D and theme-less controls fall back to these.
	ThemeDB.fallback_font = theme.default_font
	ThemeDB.fallback_font_size = theme.default_font_size
