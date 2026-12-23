extends SceneTree

const EXPECTED_LAYERS: Array[String] = [
	"world",
	"player",
	"enemy",
	"player_hurtbox",
	"enemy_hurtbox",
	"player_hitbox",
	"enemy_hitbox",
	"pickup",
	"projectile",
	"hazard",
	"interactable",
	"npc",
]

const EXPECTED_DIRECTORIES: Array[String] = [
	"res://scenes/boot",
	"res://scenes/hub",
	"res://scenes/run",
	"res://scenes/rooms",
	"res://scenes/player",
	"res://scenes/enemies",
	"res://scenes/ui",
	"res://scenes/fx",
	"res://scripts/core",
	"res://scripts/combat",
	"res://scripts/player",
	"res://scripts/ai",
	"res://scripts/run",
	"res://scripts/rooms",
	"res://scripts/items",
	"res://scripts/ui",
	"res://scripts/save",
	"res://scripts/meta",
	"res://data/weapons",
	"res://data/attacks",
	"res://data/enemies",
	"res://data/skills",
	"res://data/relics",
	"res://data/rooms",
	"res://data/config",
	"res://assets/art",
	"res://assets/audio",
	"res://assets/fonts",
	"res://tests",
]

const EXPECTED_AUTOLOADS: Array[String] = ["Events", "Meta", "Run", "Game"]

const AUTOLOAD_PATHS: Dictionary = {
	"Events": "*res://scripts/core/events.gd",
	"Meta": "*res://scripts/meta/meta_progress.gd",
	"Run": "*res://scripts/run/run_manager.gd",
	"Game": "*res://scripts/core/game.gd",
}

var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_check_project_settings()
	_check_physics_layers()
	_check_input_map()
	_check_directories()
	_check_autoloads()
	if _failures.is_empty():
		print("VERIFY PASS")
		quit(0)
		return
	for line: String in _failures:
		print(line)
	quit(1)


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _check_project_settings() -> void:
	_expect_setting("display/window/size/viewport_width", 960, "[1] viewport_width")
	_expect_setting("display/window/size/viewport_height", 540, "[1] viewport_height")
	_expect_setting("display/window/stretch/mode", "viewport", "[1] stretch mode")
	_expect_setting("display/window/stretch/aspect", "keep", "[1] stretch aspect")
	_expect_setting("display/window/stretch/scale_mode", "integer", "[1] stretch scale mode")
	var gravity: float = float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	if not is_equal_approx(gravity, 0.0):
		_fail("[1] 2d default gravity expected 0 got %s" % gravity)
	_expect_setting("rendering/renderer/rendering_method", "gl_compatibility", "[1] rendering method")
	_expect_setting("rendering/renderer/rendering_method.mobile", "gl_compatibility", "[1] mobile rendering method")
	_expect_setting("rendering/textures/canvas_textures/default_texture_filter", 0, "[1] default texture filter")
	_expect_setting("application/run/main_scene", "res://scenes/boot/boot.tscn", "[1] main scene")
	if not FileAccess.file_exists("res://scenes/boot/boot.tscn"):
		_fail("[1] main scene file missing: res://scenes/boot/boot.tscn")


func _expect_setting(key: String, expected: Variant, label: String) -> void:
	var actual: Variant = ProjectSettings.get_setting(key)
	if actual != expected:
		_fail("%s expected %s got %s" % [label, expected, actual])


func _check_physics_layers() -> void:
	if EXPECTED_LAYERS.size() != 12:
		_fail("[2] layer table must contain 12 names")
	for index: int in EXPECTED_LAYERS.size():
		var key := "layer_names/2d_physics/layer_%d" % (index + 1)
		var actual: Variant = ProjectSettings.get_setting(key, "")
		if str(actual) != EXPECTED_LAYERS[index]:
			_fail("[2] %s expected %s got %s" % [key, EXPECTED_LAYERS[index], actual])


func _check_input_map() -> void:
	_expect_key("move_left", KEY_A)
	_expect_key("move_right", KEY_D)
	_expect_key("move_up", KEY_W)
	_expect_key("move_down", KEY_S)
	_expect_key("dash", KEY_SPACE)
	_expect_mouse("light_attack", MOUSE_BUTTON_LEFT)
	_expect_mouse("heavy_attack", MOUSE_BUTTON_RIGHT)
	_expect_key("skill_1", KEY_Q)
	_expect_key("skill_2", KEY_E)
	_expect_key("ultimate", KEY_R)
	_expect_key("interact", KEY_F)
	_expect_key("pause", KEY_ESCAPE)


func _expect_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		_fail("[3] missing action %s" % action)
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode == key or key_event.keycode == key:
				return
	_fail("[3] %s missing key %s" % [action, key])


func _expect_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		_fail("[3] missing action %s" % action)
		return
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			var mouse_event := event as InputEventMouseButton
			if mouse_event.button_index == button:
				return
	_fail("[3] %s missing mouse button %s" % [action, button])


func _check_directories() -> void:
	for path: String in EXPECTED_DIRECTORIES:
		if DirAccess.open(path) == null:
			_fail("[4] missing directory %s" % path)


func _check_autoloads() -> void:
	var found := _autoload_names_in_project_file()
	if found != EXPECTED_AUTOLOADS:
		_fail("[5] autoload order expected %s got %s" % [EXPECTED_AUTOLOADS, found])
	for autoload_name: String in EXPECTED_AUTOLOADS:
		var key := "autoload/%s" % autoload_name
		var expected_path: String = str(AUTOLOAD_PATHS[autoload_name])
		var actual := str(ProjectSettings.get_setting(key, ""))
		if actual != expected_path:
			_fail("[5] %s expected %s got %s" % [key, expected_path, actual])
			continue
		var script_path := expected_path.trim_prefix("*")
		if not FileAccess.file_exists(script_path):
			_fail("[5] autoload script missing %s" % script_path)
			continue
		var loaded: Variant = load(script_path)
		if not loaded is GDScript:
			_fail("[5] %s is not a GDScript" % script_path)
			continue
		var instance: Variant = (loaded as GDScript).new()
		if not instance is Node:
			_fail("[5] %s does not extend Node" % script_path)
		if instance is Node:
			(instance as Node).free()


func _autoload_names_in_project_file() -> Array[String]:
	var names: Array[String] = []
	var text := FileAccess.get_file_as_string("res://project.godot")
	var in_autoload := false
	for raw_line: String in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("[") and line.ends_with("]"):
			in_autoload = line == "[autoload]"
			continue
		if not in_autoload or line.is_empty() or line.begins_with(";"):
			continue
		var separator := line.find("=")
		if separator > 0:
			names.append(line.substr(0, separator).strip_edges())
	return names
