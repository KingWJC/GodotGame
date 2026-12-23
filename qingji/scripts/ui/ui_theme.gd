extends RefCounted

## 营地/全局 UI 视觉真源：暗底 · 暖金描边 · 轻阴影（类哈迪斯层次，自有配色）。


static func get_theme() -> Theme:
	return build_theme()


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"hero":
			return Color(1.0, 0.78, 0.28, 1.0)
		"epic":
			return Color(0.72, 0.42, 0.95, 1.0)
		"rare":
			return Color(0.4, 0.7, 1.0, 1.0)
		_:
			return Color(0.7, 0.72, 0.75, 1.0)


static func gold() -> Color:
	return Color(0.92, 0.74, 0.38, 1.0)


static func ink() -> Color:
	return Color(0.07, 0.06, 0.09, 0.97)


static func build_theme() -> Theme:
	var theme := Theme.new()
	var font := load("res://assets/fonts/fusion_pixel_12_zh_hans.woff2") as FontFile
	if font == null:
		font = load("res://assets/fonts/fusion_pixel_12_zh_hans.ttf") as FontFile
	if font != null:
		theme.default_font = font
	theme.default_font_size = 12

	var panel_bg := panel_flat(ink(), gold(), 3, 2)
	_margins_all(panel_bg, 12, 10)
	theme.set_stylebox("panel", "Panel", panel_bg)
	theme.set_stylebox("panel", "PanelContainer", panel_bg)

	var btn_normal := panel_flat(Color(0.14, 0.11, 0.16, 1.0), Color(0.72, 0.58, 0.32, 1.0), 2, 1)
	_margins(btn_normal, 12, 8)
	var btn_hover := panel_flat(Color(0.22, 0.16, 0.2, 1.0), Color(1.0, 0.86, 0.48, 1.0), 2, 2)
	_margins(btn_hover, 12, 8)
	var btn_pressed := panel_flat(Color(0.1, 0.08, 0.1, 1.0), Color(0.55, 0.42, 0.22, 1.0), 2, 0)
	_margins(btn_pressed, 12, 8)
	var btn_disabled := panel_flat(Color(0.1, 0.1, 0.12, 0.85), Color(0.32, 0.3, 0.34, 1.0), 2, 0)
	_margins(btn_disabled, 12, 8)
	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_color("font_color", "Button", Color(0.96, 0.93, 0.86, 1.0))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.82, 1.0))
	theme.set_color("font_pressed_color", "Button", Color(0.85, 0.8, 0.7, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.5, 0.48, 0.5, 1.0))
	theme.set_font_size("font_size", "Button", 12)

	var bar_bg := panel_flat(Color(0.05, 0.04, 0.06, 0.95), Color(0.28, 0.22, 0.2, 1.0), 1, 0)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.78, 0.28, 0.32, 1.0)
	bar_fill.set_corner_radius_all(1)
	theme.set_stylebox("background", "ProgressBar", bar_bg)
	theme.set_stylebox("fill", "ProgressBar", bar_fill)

	var slider := panel_flat(Color(0.12, 0.1, 0.14, 1.0), Color(0.5, 0.4, 0.28, 1.0), 1, 0)
	theme.set_stylebox("slider", "HSlider", slider)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = gold()
	grabber.set_corner_radius_all(2)
	_margins_all(grabber, 4, 6)
	theme.set_stylebox("grabber_area", "HSlider", grabber)
	theme.set_stylebox("grabber_area_highlight", "HSlider", grabber)

	theme.set_font_size("font_size", "Label", 12)
	theme.set_color("font_color", "Label", Color(0.94, 0.91, 0.84, 1.0))
	theme.set_constant("separation", "VBoxContainer", 8)
	theme.set_constant("separation", "HBoxContainer", 8)
	return theme


## 主交互按钮（营地石碑/出发）：更大、暖色描边。
static func station_style(accent: Color) -> Dictionary:
	var normal := panel_flat(Color(0.12, 0.09, 0.12, 0.96), accent.darkened(0.15), 3, 2)
	_margins(normal, 14, 10)
	var hover := panel_flat(Color(0.2, 0.14, 0.16, 1.0), accent.lightened(0.2), 3, 3)
	_margins(hover, 14, 10)
	var pressed := panel_flat(Color(0.08, 0.06, 0.08, 1.0), accent.darkened(0.3), 3, 1)
	_margins(pressed, 14, 10)
	return {"normal": normal, "hover": hover, "pressed": pressed}


static func row_style(owned: bool = false) -> StyleBoxFlat:
	if owned:
		return panel_flat(Color(0.1, 0.1, 0.12, 0.9), Color(0.35, 0.35, 0.38, 1.0), 2, 0)
	return panel_flat(Color(0.13, 0.1, 0.14, 0.98), Color(0.55, 0.42, 0.26, 1.0), 2, 1)


static func cost_pill_style(affordable: bool) -> StyleBoxFlat:
	if affordable:
		return panel_flat(Color(0.22, 0.16, 0.08, 1.0), gold(), 8, 0)
	return panel_flat(Color(0.18, 0.08, 0.08, 1.0), Color(0.7, 0.3, 0.28, 1.0), 8, 0)


## HUD 血条：底槽 + 填充（暗金描边，圆角）。
static func bar_track(border: Color = Color(0.42, 0.32, 0.22, 1.0)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.04, 0.06, 0.92)
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 1.0
	box.content_margin_right = 1.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, 1)
	return box


static func bar_fill(fill: Color, radius: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	## 顶缘高光感：用略浅边模拟
	box.border_color = fill.lightened(0.22)
	box.border_width_top = 1
	box.border_width_bottom = 0
	box.border_width_left = 0
	box.border_width_right = 0
	return box


static func panel_flat(bg: Color, border: Color, radius: int, shadow: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	if shadow > 0:
		box.shadow_color = Color(0, 0, 0, 0.55)
		box.shadow_size = shadow
		box.shadow_offset = Vector2(0, 2)
	return box


static func _flat(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	return panel_flat(bg, border, radius, 0)


static func _margins(box: StyleBoxFlat, h: int, v: int) -> void:
	box.content_margin_left = float(h)
	box.content_margin_right = float(h)
	box.content_margin_top = float(v)
	box.content_margin_bottom = float(v)


static func _margins_all(box: StyleBoxFlat, h: int, v: int) -> void:
	_margins(box, h, v)


static func apply_to_control(root: Control) -> void:
	if root == null:
		return
	root.theme = get_theme()


static func apply_to_canvas_layer(layer: CanvasLayer) -> void:
	if layer == null:
		return
	var theme := get_theme()
	for child in layer.get_children():
		if child is Control:
			(child as Control).theme = theme
