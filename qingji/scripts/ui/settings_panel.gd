class_name SettingsPanel
extends Panel

## 音量滑块 + 全屏。写入 settings.cfg 并即时 apply。

signal closed

var _store


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)
	_store = preload("res://scripts/ui/settings_store.gd").load_or_default()
	_build()
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.fit_popup(self, 440.0, 248.0, 200.0)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "设置"
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.anchor_top_strip(title, 16, 10, 16, 24)
	title.add_theme_font_size_override("font_size", 16)
	add_child(title)
	_add_slider("主音量", "master", 40)
	_add_slider("音乐", "music", 80)
	_add_slider("音效", "sfx", 120)
	var full := CheckButton.new()
	full.name = "Fullscreen"
	full.text = "全屏"
	Layout.anchor_top_strip(full, 16, 168, 16, 28)
	full.button_pressed = bool(_store.fullscreen)
	full.toggled.connect(_on_fullscreen)
	add_child(full)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(100, 32)
	Layout.anchor_bottom_center(close, 120, 32, 12)
	close.pressed.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_cancel")
		_store.save_settings()
		closed.emit()
		visible = false
	)
	close.mouse_entered.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
	)
	add_child(close)


func _add_slider(label_text: String, key: String, y: float) -> void:
	var lab := Label.new()
	lab.text = label_text
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.anchor_top_strip(lab, 16, y, 16, 20)
	add_child(lab)
	var slider := HSlider.new()
	slider.name = key.capitalize() + "Slider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	Layout.anchor_top_strip(slider, 96, y + 2, 16, 20)
	match key:
		"master":
			slider.value = float(_store.master_volume)
		"music":
			slider.value = float(_store.music_volume)
		"sfx":
			slider.value = float(_store.sfx_volume)
	slider.value_changed.connect(func(v: float) -> void:
		match key:
			"master":
				_store.master_volume = v
			"music":
				_store.music_volume = v
			"sfx":
				_store.sfx_volume = v
		_store.apply()
		_store.save_settings()
	)
	add_child(slider)


func _on_fullscreen(on: bool) -> void:
	_store.fullscreen = on
	_store.apply()
	_store.save_settings()
