extends SceneTree

## 生成 assets/ui/theme.tres（依赖 Fusion Pixel 字体）。


func _init() -> void:
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var theme: Theme = UiTheme.build_theme()
	if theme.default_font == null:
		push_error("missing font res://assets/fonts/fusion_pixel_12_zh_hans.woff2")
		quit(1)
		return
	var err := ResourceSaver.save(theme, "res://assets/ui/theme.tres")
	if err != OK:
		push_error("save theme failed %d" % err)
		quit(1)
		return
	print("THEME res://assets/ui/theme.tres")
	quit(0)
