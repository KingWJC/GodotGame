class_name RoutePicker
extends Control

## 清房后选路。卡片化；1/2/3 或鼠标；超时选第 0 项。面板居中于逻辑视口。

signal chosen(index: int)

var options: Array = []
var _timeout_frames: int = 600
var _frames: int = 0
var _done: bool = false
var _timer: ProgressBar


func setup(next_options: Array, timeout_frames: int) -> void:
	options = next_options.duplicate(true)
	_timeout_frames = maxi(1, timeout_frames)
	_frames = 0
	_done = false
	_rebuild()


func _ready() -> void:
	add_to_group("route_picker")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)


func _process(_delta: float) -> void:
	if _done or not visible:
		return
	_frames += 1
	var remain := maxi(0, _timeout_frames - _frames)
	var timer := get_node_or_null("Panel/Timer") as Label
	if timer != null:
		timer.text = "默认第1项 %.0fs" % (float(remain) / 60.0)
	if _timer != null:
		_timer.value = float(remain)
	if _frames >= _timeout_frames:
		pick(0)


func _unhandled_input(event: InputEvent) -> void:
	if _done or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			pick(0)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_2 and options.size() > 1:
			pick(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_3 and options.size() > 2:
			pick(2)
			get_viewport().set_input_as_handled()


func pick(index: int) -> void:
	if _done:
		return
	_done = true
	var clamped := clampi(index, 0, maxi(0, options.size() - 1))
	visible = false
	chosen.emit(clamped)
	var host := get_parent()
	queue_free()
	if host is CanvasLayer:
		host.queue_free()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.72)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	panel.clip_contents = true
	var n := maxi(1, options.size())
	var row_h := 64.0
	var panel_w := 560.0
	var panel_h := 52.0 + float(n) * row_h + 16.0
	Layout.fit_popup(panel, panel_w, panel_h, 120.0)
	add_child(panel)
	var inner_w := panel_w - 32.0
	var title := Label.new()
	title.text = "选择下一扇门"
	title.position = Vector2(16, 8)
	title.size = Vector2(inner_w * 0.55, 22)
	title.add_theme_font_size_override("font_size", 15)
	panel.add_child(title)
	var timer := Label.new()
	timer.name = "Timer"
	timer.position = Vector2(16.0 + inner_w * 0.5, 8)
	timer.size = Vector2(inner_w * 0.5, 22)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer.add_theme_font_size_override("font_size", 12)
	panel.add_child(timer)
	_timer = ProgressBar.new()
	_timer.name = "TimeoutBar"
	_timer.position = Vector2(16, 32)
	_timer.size = Vector2(inner_w, 8)
	_timer.max_value = float(_timeout_frames)
	_timer.value = float(_timeout_frames)
	_timer.show_percentage = false
	panel.add_child(_timer)
	for i in options.size():
		var opt: Dictionary = options[i]
		var btn := Button.new()
		btn.name = "Option%d" % i
		btn.position = Vector2(16, 48.0 + float(i) * row_h)
		btn.size = Vector2(inner_w, row_h - 8.0)
		btn.clip_text = true
		btn.text = ""
		btn.pressed.connect(pick.bind(i))
		panel.add_child(btn)
		var icon := TextureRect.new()
		icon.texture = _icon_for(str(opt.get("type", "")))
		icon.custom_minimum_size = Vector2(36, 36)
		icon.size = Vector2(36, 36)
		icon.position = Vector2(10, 10)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)
		var key := Label.new()
		key.text = str(i + 1)
		key.position = Vector2(54, 6)
		key.size = Vector2(24, 20)
		key.add_theme_font_size_override("font_size", 16)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(key)
		var name_l := Label.new()
		var preview := str(opt.get("reward_preview", ""))
		if preview.is_empty():
			name_l.text = "%s" % _type_cn(str(opt.get("type", "?")))
		else:
			name_l.text = "%s · %s" % [_type_cn(str(opt.get("type", "?"))), preview]
		name_l.position = Vector2(80, 6)
		name_l.size = Vector2(320, 22)
		name_l.clip_text = true
		name_l.add_theme_font_size_override("font_size", 14)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(name_l)
		var desc := Label.new()
		desc.text = _desc_for(str(opt.get("type", "")))
		desc.position = Vector2(80, 30)
		desc.size = Vector2(320, 20)
		desc.clip_text = true
		desc.modulate = Color(0.75, 0.8, 0.88, 1.0)
		desc.add_theme_font_size_override("font_size", 11)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(desc)


func _type_cn(type_name: String) -> String:
	match type_name:
		"combat":
			return "战斗"
		"elite":
			return "精英"
		"treasure":
			return "宝箱"
		"shop":
			return "商店"
		"event":
			return "事件"
		"boss":
			return "Boss"
		_:
			return type_name


func _desc_for(type_name: String) -> String:
	match type_name:
		"combat":
			return "清波战斗 · 三选一奖励"
		"elite":
			return "强敌编队 · 丰厚徽记"
		"treasure":
			return "开箱获遗物"
		"shop":
			return "花费徽记购买"
		"event":
			return "二选一文本事件"
		"boss":
			return "本局终点"
		_:
			return type_name


func _icon_for(type_name: String) -> Texture2D:
	match type_name:
		"treasure":
			var chest := load("res://assets/art/props/chest.png") as Texture2D
			return chest if chest != null else load("res://assets/art/ui/icon_relic.png") as Texture2D
		"shop":
			return load("res://assets/art/ui/icon_sigil.png") as Texture2D
		"elite":
			return load("res://assets/art/ui/icon_skill.png") as Texture2D
		"boss":
			return load("res://assets/art/ui/icon_skill.png") as Texture2D
		"event":
			return load("res://assets/art/decor/scroll.png") as Texture2D
		_:
			return load("res://assets/art/ui/icon_stat.png") as Texture2D
