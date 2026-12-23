extends Node

## 非 headless：拍 arena 三变体 + 其余房各 1。输出 tests/out/c11_*.png

const OUT_DIR := "res://tests/out"

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)
	## arena 三变体：临时用固定 seed 强制变体
	var arena_seeds: Array[int] = [100, 101, 102]
	var names: PackedStringArray = PackedStringArray(["c11_arena_a", "c11_arena_b", "c11_arena_c"])
	for i in 3:
		Run.end_run()
		Run.auto_reward = false
		Run.start_run(arena_seeds[i])
		var run_root := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
		add_child(run_root)
		await Run.wait_until_idle()
		if Run.reward_open:
			Run.choose_reward(0)
		get_tree().paused = false
		await Run.change_room("res://scenes/rooms/room_arena.tscn")
		if Run.reward_open:
			Run.choose_reward(0)
		get_tree().paused = false
		await get_tree().create_timer(0.4).timeout
		await _capture(names[i])
		run_root.queue_free()
		Run.end_run()
		await get_tree().process_frame

	var others: Array[Dictionary] = [
		{"path": "res://scenes/rooms/room_pillars.tscn", "name": "c11_pillars"},
		{"path": "res://scenes/rooms/room_corridor.tscn", "name": "c11_corridor"},
		{"path": "res://scenes/rooms/room_elite.tscn", "name": "c11_elite"},
		{"path": "res://scenes/rooms/room_treasure.tscn", "name": "c11_treasure"},
		{"path": "res://scenes/rooms/room_shop.tscn", "name": "c11_shop"},
		{"path": "res://scenes/rooms/room_fountain.tscn", "name": "c11_fountain"},
		{"path": "res://scenes/rooms/room_boss.tscn", "name": "c11_boss"},
	]
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run2 := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run2)
	await Run.wait_until_idle()
	if Run.reward_open:
		Run.choose_reward(0)
	get_tree().paused = false
	for entry: Dictionary in others:
		await Run.change_room(str(entry["path"]))
		if Run.reward_open:
			Run.choose_reward(0)
		get_tree().paused = false
		await get_tree().create_timer(0.4).timeout
		await _capture(str(entry["name"]))
	run2.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE ART PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE ART FAIL")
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
