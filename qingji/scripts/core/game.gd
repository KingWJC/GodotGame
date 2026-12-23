extends Node

## 全局轻量服务：音频总线设置、手柄补充映射。不新增 Autoload。

var settings
var pause_blocked: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	settings = preload("res://scripts/ui/settings_store.gd").load_or_default()
	settings.apply()
	_append_gamepad_bindings()
	var manager := (load("res://scripts/audio/audio_manager.gd") as GDScript).new() as Node
	manager.name = "AudioManager"
	add_child(manager)


func _ensure_audio_buses() -> void:
	## default_bus_layout.tres 由 project 引用；若缺失则运行时补 Music/SFX。
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func _append_gamepad_bindings() -> void:
	## 只追加手柄事件，不改已有键鼠。标题→营地→区域→Boss→结算全流程可操。
	_add_joy_action("pause", JOY_BUTTON_START)
	_add_joy_action("interact", JOY_BUTTON_A)
	_add_joy_action("dash", JOY_BUTTON_B)
	_add_joy_action("light_attack", JOY_BUTTON_X)
	_add_joy_action("heavy_attack", JOY_BUTTON_Y)
	_add_joy_action("skill_1", JOY_BUTTON_LEFT_SHOULDER)
	_add_joy_action("skill_2", JOY_BUTTON_RIGHT_SHOULDER)
	_add_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	## UI 导航（标题/营地/选路/暂停）
	_add_joy_action("ui_accept", JOY_BUTTON_A)
	_add_joy_action("ui_cancel", JOY_BUTTON_B)
	_add_joy_axis("ui_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("ui_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_axis("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	_add_joy_axis("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	_add_joy_action("ui_left", JOY_BUTTON_DPAD_LEFT)
	_add_joy_action("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_add_joy_action("ui_up", JOY_BUTTON_DPAD_UP)
	_add_joy_action("ui_down", JOY_BUTTON_DPAD_DOWN)


func _add_joy_action(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == button:
			return
	var joy := InputEventJoypadButton.new()
	joy.button_index = button
	InputMap.action_add_event(action, joy)


func _add_joy_axis(action: String, axis: int, axis_value: float) -> void:
	if not InputMap.has_action(action):
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			if motion.axis == axis and signf(motion.axis_value) == signf(axis_value):
				return
	var joy := InputEventJoypadMotion.new()
	joy.axis = axis
	joy.axis_value = axis_value
	InputMap.action_add_event(action, joy)
