extends Node

## 标题页。保留 BOOT OK、smoke-loop、调试 Boss。菜单居中，底栏不与菜单重叠。


func _ready() -> void:
	print("BOOT OK")
	if OS.get_cmdline_user_args().has("smoke-loop"):
		var packed := load("res://tests/export_smoke.gd") as GDScript
		var driver: Node = packed.new() as Node
		driver.name = "ExportSmoke"
		Run.add_child(driver)
		return
	preload("res://scripts/audio/audio_manager.gd").cue_bgm_key("hub")
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var layer := CanvasLayer.new()
	layer.name = "TitleLayer"
	add_child(layer)
	var root := Control.new()
	root.name = "BootUI"
	Layout.fill_parent(root)
	layer.add_child(root)
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(root)

	var wash := ColorRect.new()
	wash.color = Color(0.05, 0.04, 0.07, 1.0)
	Layout.fill_parent(wash)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)

	var glow := ColorRect.new()
	glow.color = Color(0.35, 0.18, 0.1, 0.18)
	glow.position = Vector2((Layout.VIEW_W - 420.0) * 0.5, 48)
	glow.size = Vector2(420, 140)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(glow)

	var title := Label.new()
	title.name = "GameTitle"
	title.text = "青棘轮回"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 64)
	title.size = Vector2(Layout.VIEW_W, 40)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55, 1.0))
	root.add_child(title)

	var sub := Label.new()
	sub.text = "徽记重来 · 拼出不同的自己"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 108)
	sub.size = Vector2(Layout.VIEW_W, 24)
	sub.modulate = Color(0.78, 0.72, 0.62, 1.0)
	sub.add_theme_font_size_override("font_size", 12)
	root.add_child(sub)

	## 菜单区：标题下方 ~ 底栏上方，垂直居中，按钮紧凑。
	var menu := VBoxContainer.new()
	menu.name = "MainMenu"
	menu.add_theme_constant_override("separation", 6)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(menu)
	_add_menu_btn(menu, "开始游戏", _on_start_run)
	_add_menu_btn(menu, "设置", _on_settings)
	_add_menu_btn(menu, "制作与许可", _on_credits)
	_add_menu_btn(menu, "退出", _on_quit)
	var show_debug := OS.is_debug_build() or OS.get_cmdline_user_args().has("debug-boss")
	if show_debug:
		var debug := Button.new()
		debug.name = "DebugBossBtn"
		debug.text = "调试 Boss"
		debug.custom_minimum_size = Vector2(220, 36)
		debug.add_theme_font_size_override("font_size", 11)
		var styles: Dictionary = UiTheme.station_style(Color(0.55, 0.45, 0.4))
		debug.add_theme_stylebox_override("normal", styles["normal"])
		debug.add_theme_stylebox_override("hover", styles["hover"])
		debug.add_theme_stylebox_override("pressed", styles["pressed"])
		debug.pressed.connect(_on_debug_boss)
		menu.add_child(debug)

	var menu_w := 220.0
	var menu_h := 4 * 36 + 3 * 8 + (36 if show_debug else 0)
	menu.position = Vector2((Layout.VIEW_W - menu_w) * 0.5, 168)
	menu.size = Vector2(menu_w, float(menu_h))
	menu.custom_minimum_size = Vector2(menu_w, float(menu_h))

	## 底栏独占，绝不与菜单重叠。
	var bar := Layout.bottom_bar_rect()
	var keys := Label.new()
	keys.name = "KeyHints"
	keys.text = "WASD/摇杆移动 · 鼠标攻 · Space/B 翻滚 · QE 技能 · F/A 交互 · Esc 暂停"
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.position = bar.position
	keys.size = bar.size
	keys.add_theme_font_size_override("font_size", 10)
	keys.modulate = Color(0.65, 0.68, 0.72, 1.0)
	keys.clip_text = true
	root.add_child(keys)

	var settings := SettingsPanel.new()
	settings.name = "SettingsPanel"
	settings.visible = false
	Layout.clamp_panel_in_view(settings, Vector2(420, 260))
	settings.closed.connect(func() -> void: settings.visible = false)
	root.add_child(settings)

	var credits := Panel.new()
	credits.name = "CreditsPanel"
	credits.visible = false
	root.add_child(credits)
	var cred_text := Label.new()
	cred_text.text = "青棘轮回\n引擎 Godot 4.7 · 素材 Ninja Adventure CC0\n字体 Fusion Pixel OFL\n详见 ASSETS_LICENSE.md"
	cred_text.add_theme_font_size_override("font_size", 14)
	credits.add_child(cred_text)
	var cred_close := Button.new()
	cred_close.text = "关闭"
	cred_close.custom_minimum_size = Vector2(120, 32)
	cred_close.pressed.connect(func() -> void: credits.visible = false)
	credits.add_child(cred_close)
	var cred_w := 420.0
	var cred_h := Layout.text_block_height(cred_text, cred_w, 72.0)
	Layout.fit_popup(credits, cred_w + 40.0, 20.0 + cred_h + 56.0, 160.0)
	Layout.anchor_top_strip(cred_text, 20, 16, 20, cred_h)
	Layout.anchor_bottom_center(cred_close, 120, 32, 12)


func _add_menu_btn(host: VBoxContainer, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 36)
	b.focus_mode = Control.FOCUS_ALL
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var styles: Dictionary = UiTheme.station_style(UiTheme.gold())
	b.add_theme_stylebox_override("normal", styles["normal"])
	b.add_theme_stylebox_override("hover", styles["hover"])
	b.add_theme_stylebox_override("pressed", styles["pressed"])
	b.add_theme_stylebox_override("focus", styles["hover"])
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
		cb.call()
	)
	b.mouse_entered.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
		b.grab_focus()
	)
	host.add_child(b)
	if host.get_child_count() == 1:
		b.grab_focus()


func _on_start_run() -> void:
	preload("res://scripts/audio/audio_manager.gd").cue_bgm_key("hub")
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")


func _on_settings() -> void:
	var panel := get_node_or_null("TitleLayer/BootUI/SettingsPanel") as SettingsPanel
	if panel != null:
		panel.visible = true


func _on_credits() -> void:
	var panel := get_node_or_null("TitleLayer/BootUI/CreditsPanel") as Panel
	if panel != null:
		panel.visible = true


func _on_quit() -> void:
	get_tree().quit()


func _on_debug_boss() -> void:
	var existing := get_node_or_null("TitleLayer/BootUI/DebugLoadout")
	if existing != null:
		existing.queue_free()
	var panel: Control = (preload("res://scripts/ui/debug_loadout.gd") as GDScript).new() as Control
	panel.name = "DebugLoadout"
	var root := get_node_or_null("TitleLayer/BootUI")
	if root == null:
		return
	root.add_child(panel)
