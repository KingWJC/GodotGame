extends Node

## 导出包冒烟驱动（常驻 root）。

var _step: int = 0
var _frames: int = 0
var _saw_result: bool = false
var _hold: int = 0
var _hub_scene: Node = null
var _run_scene: Node = null
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_had_main = FileAccess.file_exists(Meta.SAVE_PATH)
	_had_bak = FileAccess.file_exists(Meta.BAK_PATH)
	if _had_main:
		_saved_main = FileAccess.get_file_as_string(Meta.SAVE_PATH)
	if _had_bak:
		_saved_bak = FileAccess.get_file_as_string(Meta.BAK_PATH)
	Meta.wipe_memory()
	Meta.save()
	print("EXPORT boot → hub")
	call_deferred("_go_hub")


func _go_hub() -> void:
	get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")


func _process(_delta: float) -> void:
	_frames += 1
	if _frames > 3600:
		var scene_now := get_tree().current_scene
		var path_now := "" if scene_now == null else str(scene_now.scene_file_path)
		print("EXPORT SMOKE FAIL timeout step=%d scene=%s saw=%s" % [_step, path_now, str(_saw_result)])
		_restore()
		get_tree().quit(1)
		return
	var scene := get_tree().current_scene
	var scene_path := "" if scene == null else str(scene.scene_file_path)
	if _step == 0 and scene_path.ends_with("hub.tscn") and _frames > 5:
		_step = 1
		print("EXPORT step1 depart")
		Run.start_run(1)
		get_tree().change_scene_to_file("res://scenes/run/run.tscn")
		return
	if _step == 1 and scene_path.ends_with("run.tscn") and Run.floor >= 1 and not Run._busy:
		var player := get_tree().get_first_node_in_group("run_player") as PlayerController
		if player != null and player.hp > 0.0:
			print("EXPORT step2 kill player")
			player.receive_hit(10000.0, 0.0, Vector2.LEFT)
			_step = 2
		return
	if _step == 2 and Run._result_ui != null and is_instance_valid(Run._result_ui):
		_saw_result = true
		return
	if _step == 2 and _saw_result and scene_path.ends_with("hub.tscn"):
		_step = 3
		_hub_scene = scene
		_hold = 0
		print("EXPORT step3 back hub")
		return
	if _step == 3:
		if scene != _hub_scene:
			_fail("hub was reloaded after the result screen")
			return
		if Run.active or get_tree().paused:
			_fail("hub entered with active=%s paused=%s" % [str(Run.active), str(get_tree().paused)])
			return
		_hold += 1
		if _hold >= 60:
			_step = 4
			print("EXPORT step4 second depart")
			scene.call("_depart")
		return
	if _step == 4 and scene_path.ends_with("run.tscn") and Run.floor >= 1 and not Run._busy:
		_step = 5
		_run_scene = scene
		_hold = 0
		print("EXPORT step5 hold second run")
		return
	if _step == 5:
		if scene != _run_scene:
			_fail("second run was pulled back to %s" % scene_path)
			return
		_hold += 1
		if _hold >= 180:
			set_process(false)
			print("EXPORT SMOKE PASS")
			_restore()
			queue_free()
			get_tree().quit(0)


func _fail(message: String) -> void:
	set_process(false)
	print("EXPORT SMOKE FAIL %s" % message)
	_restore()
	queue_free()
	get_tree().quit(1)


func _restore() -> void:
	if _had_main:
		var f := FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(_saved_main)
			f.close()
	elif FileAccess.file_exists(Meta.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.SAVE_PATH))
	if _had_bak:
		var b := FileAccess.open(Meta.BAK_PATH, FileAccess.WRITE)
		if b:
			b.store_string(_saved_bak)
			b.close()
	elif FileAccess.file_exists(Meta.BAK_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.BAK_PATH))
