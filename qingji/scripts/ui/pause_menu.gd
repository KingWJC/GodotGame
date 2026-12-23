class_name PauseMenu
extends CanvasLayer

## Esc 暂停：继续 / 设置 / 放弃本局。ALWAYS；奖励打开时不得叠加。

signal abandoned

var _panel: Panel
var _confirm: Panel
var _settings: SettingsPanel
var open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 80
	visible = false
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var root := Control.new()
	root.name = "Root"
	Layout.fill_parent(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply_to_control(root)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	_panel = Panel.new()
	_panel.name = "PausePanel"
	root.add_child(_panel)
	var title := Label.new()
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	_panel.add_child(title)
	var build := Label.new()
	build.name = "BuildLabel"
	build.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	build.add_theme_font_size_override("font_size", 12)
	build.modulate = Color(0.85, 0.9, 0.95, 1.0)
	_panel.add_child(build)
	_btn("继续", _resume).name = "ResumeBtn"
	_btn("设置", _open_settings).name = "SettingsBtn"
	_btn("放弃本局", _ask_abandon).name = "AbandonBtn"
	var hint := Label.new()
	hint.text = "Esc 继续"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color(0.7, 0.75, 0.85, 1.0)
	_panel.add_child(hint)
	_layout_pause()
	_confirm = Panel.new()
	_confirm.name = "ConfirmPanel"
	_confirm.visible = false
	root.add_child(_confirm)
	var ask := Label.new()
	ask.text = "放弃本局并回营地？\n（不写中途存档）"
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.add_theme_font_size_override("font_size", 14)
	_confirm.add_child(ask)
	var yes := Button.new()
	yes.name = "ConfirmYes"
	yes.text = "确认放弃"
	yes.custom_minimum_size = Vector2(120, 32)
	yes.pressed.connect(_do_abandon)
	_confirm.add_child(yes)
	var no := Button.new()
	no.name = "ConfirmNo"
	no.text = "取消"
	no.custom_minimum_size = Vector2(100, 32)
	no.pressed.connect(func() -> void: _confirm.visible = false)
	_confirm.add_child(no)
	var ask_h := Layout.text_block_height(ask, 280.0, 40.0)
	Layout.fit_popup(_confirm, 320.0, 16.0 + ask_h + 56.0, 120.0)
	Layout.anchor_top_strip(ask, 16, 12, 16, ask_h)
	yes.anchor_left = 0.0
	yes.anchor_right = 0.0
	yes.anchor_top = 1.0
	yes.anchor_bottom = 1.0
	yes.offset_left = 16.0
	yes.offset_right = 148.0
	yes.offset_top = -44.0
	yes.offset_bottom = -12.0
	no.anchor_left = 1.0
	no.anchor_right = 1.0
	no.anchor_top = 1.0
	no.anchor_bottom = 1.0
	no.offset_left = -128.0
	no.offset_right = -16.0
	no.offset_top = -44.0
	no.offset_bottom = -12.0
	_settings = SettingsPanel.new()
	_settings.name = "SettingsPanel"
	_settings.visible = false
	Layout.clamp_panel_in_view(_settings, Vector2(420, 260))
	_settings.closed.connect(func() -> void: _settings.visible = false)
	root.add_child(_settings)


func toggle() -> void:
	if open:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	if Run.reward_open or Run.route_open:
		return
	if Run.get("_result_ui") != null and is_instance_valid(Run.get("_result_ui")):
		return
	open = true
	visible = true
	_confirm.visible = false
	if _settings != null:
		_settings.visible = false
	var build := _panel.get_node_or_null("BuildLabel") as Label
	if build != null and Run.has_method("build_summary"):
		build.text = Run.build_summary().replace(" 技能", "\n技能").replace(" 遗物", "\n遗物").replace(" 祝福", "\n祝福")
		_layout_pause()
	## 手柄：聚焦继续
	var resume := _panel.get_node_or_null("ResumeBtn") as Button
	if resume != null:
		resume.grab_focus()
	get_tree().paused = true


func close_menu() -> void:
	open = false
	visible = false
	_confirm.visible = false
	if _settings != null:
		_settings.visible = false
	if not Run.reward_open and not Run.route_open:
		get_tree().paused = false


func _layout_pause() -> void:
	if _panel == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var inner_w := 360.0
	var build := _panel.get_node_or_null("BuildLabel") as Label
	var build_h := Layout.text_block_height(build, inner_w, 36.0)
	var content_h := 16.0 + 28.0 + 8.0 + build_h + 12.0 + 3.0 * 36.0 + 8.0 + 22.0 + 12.0
	Layout.fit_popup(_panel, inner_w + 32.0, content_h, 200.0)
	var title := _panel.get_child(0) as Control
	Layout.anchor_top_strip(title, 16, 10, 16, 24)
	Layout.anchor_top_strip(build, 16, 40, 16, build_h)
	var y := 40.0 + build_h + 12.0
	for node_name in ["ResumeBtn", "SettingsBtn", "AbandonBtn"]:
		var b := _panel.get_node_or_null(node_name) as Button
		if b == null:
			continue
		b.anchor_left = 0.5
		b.anchor_right = 0.5
		b.anchor_top = 0.0
		b.anchor_bottom = 0.0
		b.offset_left = -100.0
		b.offset_right = 100.0
		b.offset_top = y
		b.offset_bottom = y + 32.0
		y += 36.0
	for c in _panel.get_children():
		if c is Label and str(c.name) != "BuildLabel" and (c as Label).text == "Esc 继续":
			Layout.anchor_bottom_center(c, inner_w, 20, 8)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 32)
	b.pressed.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
		cb.call()
	)
	b.mouse_entered.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
	)
	_panel.add_child(b)
	return b


func _resume() -> void:
	close_menu()


func _open_settings() -> void:
	_settings.visible = true


func _ask_abandon() -> void:
	_confirm.visible = true


func _do_abandon() -> void:
	open = false
	visible = false
	get_tree().paused = false
	abandoned.emit()
	## 与败北一致：本局徽记入账 + 记一局失败，再清 Run。
	if Run.has_method("abandon_run"):
		Run.abandon_run()
	else:
		Run.end_run()
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")
	queue_free()
