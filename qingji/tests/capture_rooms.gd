extends Node

## 非 headless：拍 8 房灰盒尺寸与镜头。

const OUT_DIR := "res://tests/out"
const ROOMS: Array[Dictionary] = [
	{"path": "res://scenes/rooms/room_arena.tscn", "name": "c6_arena"},
	{"path": "res://scenes/rooms/room_pillars.tscn", "name": "c6_pillars"},
	{"path": "res://scenes/rooms/room_corridor.tscn", "name": "c6_corridor"},
	{"path": "res://scenes/rooms/room_elite.tscn", "name": "c6_elite"},
	{"path": "res://scenes/rooms/room_treasure.tscn", "name": "c6_treasure"},
	{"path": "res://scenes/rooms/room_shop.tscn", "name": "c6_shop"},
	{"path": "res://scenes/rooms/room_fountain.tscn", "name": "c6_fountain"},
	{"path": "res://scenes/rooms/room_boss.tscn", "name": "c6_boss"},
]

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run_root := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run_root)
	await Run.wait_until_idle()
	if Run.reward_open:
		Run.choose_reward(0)
	get_tree().paused = false
	for entry: Dictionary in ROOMS:
		await Run.change_room(str(entry["path"]))
		if Run.reward_open:
			Run.choose_reward(0)
		get_tree().paused = false
		await get_tree().create_timer(0.45).timeout
		await _capture(str(entry["name"]))
	run_root.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE ROOMS PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE ROOMS FAIL")
		get_tree().quit(1)


func _capture(file_stem: String) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_failures.append(file_stem)
		return
	var path := "%s/%s.png" % [OUT_DIR, file_stem]
	var err := img.save_png(path)
	print("SHOT %s err=%d" % [path, err])
	if err != OK:
		_failures.append(file_stem)
