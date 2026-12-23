class_name DialoguePanel
extends Control

## 可跳过对话框；暗金主题；无语音。挂在营地/局内 CanvasLayer。

signal finished(def: Resource)

var _def: Resource = null
var _lines: PackedStringArray = PackedStringArray()
var _index: int = 0
var _body: Label
var _name_l: Label
var _portrait: TextureRect
var _hint: Label
var _choice_row: HBoxContainer
var _awaiting_choice: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.02, 0.01, 0.03, 0.72)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := Panel.new()
	panel.name = "Box"
	var box_w: float = minf(760.0, float(Layout.VIEW_W) - 48.0)
	var box_h := 148.0
	panel.position = Vector2((Layout.VIEW_W - box_w) * 0.5, Layout.VIEW_H - box_h - 28.0)
	panel.size = Vector2(box_w, box_h)
	var shell: StyleBoxFlat = UiTheme.panel_flat(UiTheme.ink(), UiTheme.gold(), 3, 3)
	shell.content_margin_left = 12.0
	shell.content_margin_right = 12.0
	shell.content_margin_top = 10.0
	shell.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", shell)
	add_child(panel)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.position = Vector2(12, 12)
	_portrait.size = Vector2(64, 64)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(_portrait)
	_name_l = Label.new()
	_name_l.name = "Speaker"
	_name_l.position = Vector2(88, 8)
	_name_l.size = Vector2(box_w - 180.0, 22)
	_name_l.add_theme_font_size_override("font_size", 13)
	_name_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55, 1.0))
	panel.add_child(_name_l)
	_body = Label.new()
	_body.name = "Body"
	_body.position = Vector2(88, 32)
	_body.size = Vector2(box_w - 120.0, 72)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_size_override("font_size", 12)
	panel.add_child(_body)
	_hint = Label.new()
	_hint.text = "空格/Enter/A 继续 · Esc/B 跳过"
	_hint.position = Vector2(box_w - 280.0, box_h - 22.0)
	_hint.size = Vector2(240, 16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.modulate = Color(0.7, 0.68, 0.62, 0.9)
	_hint.add_theme_font_size_override("font_size", 10)
	panel.add_child(_hint)
	var skip := Button.new()
	skip.name = "SkipBtn"
	skip.text = "跳过"
	skip.position = Vector2(box_w - 80.0, 8)
	skip.custom_minimum_size = Vector2(64, 24)
	skip.pressed.connect(_skip)
	panel.add_child(skip)
	_choice_row = HBoxContainer.new()
	_choice_row.name = "ChoiceRow"
	_choice_row.position = Vector2(88, 96)
	_choice_row.custom_minimum_size = Vector2(box_w - 120.0, 32)
	_choice_row.add_theme_constant_override("separation", 8)
	_choice_row.visible = false
	panel.add_child(_choice_row)


func open_def(def: Resource) -> void:
	if def == null:
		return
	_def = def
	_lines = PackedStringArray(def.get("lines"))
	_index = 0
	_awaiting_choice = false
	_clear_choices()
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var info: Dictionary = Director.npc_info(str(def.get("npc_id")))
	_name_l.text = str(info.get("name", ""))
	var tex_path := str(info.get("portrait", ""))
	if ResourceLoader.exists(tex_path):
		_portrait.texture = load(tex_path) as Texture2D
	visible = true
	_show_line()
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")


func open_raw(speaker: String, portrait_path: String, lines: PackedStringArray) -> void:
	_def = null
	_lines = lines
	_index = 0
	_awaiting_choice = false
	_clear_choices()
	_name_l.text = speaker
	if ResourceLoader.exists(portrait_path):
		_portrait.texture = load(portrait_path) as Texture2D
	else:
		_portrait.texture = load("res://assets/art/ui/icon_stat.png") as Texture2D
	visible = true
	_show_line()


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _awaiting_choice:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_1:
				_pick_choice(0)
				get_viewport().set_input_as_handled()
				return
			if event.keycode == KEY_2:
				_pick_choice(1)
				get_viewport().set_input_as_handled()
				return
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		_skip()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		get_viewport().set_input_as_handled()


func _fit_box() -> void:
	var panel := get_node_or_null("Box") as Panel
	if panel == null or _body == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var box_w: float = minf(760.0, float(Layout.VIEW_W) - 48.0)
	var body_h := Layout.text_block_height(_body, box_w - 120.0, 48.0)
	var extra := 36.0 if _choice_row != null and _choice_row.visible else 0.0
	var box_h: float = clampf(28.0 + body_h + 36.0 + extra, 128.0, 260.0)
	panel.position = Vector2((float(Layout.VIEW_W) - box_w) * 0.5, float(Layout.VIEW_H) - box_h - 24.0)
	panel.size = Vector2(box_w, box_h)
	_body.size = Vector2(box_w - 120.0, body_h)
	if _name_l != null:
		_name_l.size = Vector2(box_w - 180.0, 22)
	if _hint != null:
		_hint.position = Vector2(box_w - 280.0, box_h - 22.0)
	var skip := panel.get_node_or_null("SkipBtn") as Button
	if skip != null:
		skip.position = Vector2(box_w - 80.0, 8)
	if _choice_row != null:
		_choice_row.position = Vector2(88, box_h - 44.0)
		_choice_row.custom_minimum_size = Vector2(box_w - 120.0, 32)


func _show_line() -> void:
	if _index >= _lines.size():
		if _try_show_choices():
			return
		_finish()
		return
	_body.text = str(_lines[_index])
	_fit_box()


func _advance() -> void:
	if _awaiting_choice:
		return
	_index += 1
	if _index >= _lines.size():
		if _try_show_choices():
			return
		_finish()
	else:
		_show_line()
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")


func _try_show_choices() -> bool:
	if _def == null:
		return false
	var a := str(_def.get("choice_a_label"))
	var b := str(_def.get("choice_b_label"))
	if a == "" or b == "":
		return false
	_awaiting_choice = true
	_clear_choices()
	_body.text = "你怎么选？"
	_hint.text = "1 / 2 选择"
	_fit_box()
	_choice_row.visible = true
	_add_choice_btn("1  %s" % a, 0)
	_add_choice_btn("2  %s" % b, 1)
	return true


func _add_choice_btn(text: String, index: int) -> void:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(210, 26)
	btn.pressed.connect(func() -> void: _pick_choice(index))
	_choice_row.add_child(btn)


func _pick_choice(index: int) -> void:
	if not _awaiting_choice or _def == null:
		return
	var raw := str(_def.get("choice_a_flag") if index == 0 else _def.get("choice_b_flag"))
	preload("res://scripts/story/dialogue_director.gd").apply_choice_flag(raw)
	_awaiting_choice = false
	_clear_choices()
	_hint.text = "空格/Enter/A 继续 · Esc/B 跳过"
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
	_finish()


func _clear_choices() -> void:
	if _choice_row == null:
		return
	for c in _choice_row.get_children():
		c.queue_free()
	_choice_row.visible = false


func _skip() -> void:
	if _awaiting_choice:
		return ## 路线选择不可跳过
	preload("res://scripts/audio/audio_manager.gd").cue("ui_cancel")
	_finish()


func _finish() -> void:
	visible = false
	_awaiting_choice = false
	_clear_choices()
	var done := _def
	if done != null:
		preload("res://scripts/story/dialogue_director.gd").mark_read(done)
	_def = null
	finished.emit(done)
