extends Node

const OUT_DIR := "res://tests/out"
const ROOMS: Array[Dictionary] = [
	{"path": "res://scenes/rooms/room_arena.tscn", "name": "c8_arena"},
	{"path": "res://scenes/rooms/room_pillars.tscn", "name": "c8_pillars"},
	{"path": "res://scenes/rooms/room_corridor.tscn", "name": "c8_corridor"},
	{"path": "res://scenes/rooms/room_elite.tscn", "name": "c8_elite"},
	{"path": "res://scenes/rooms/room_treasure.tscn", "name": "c8_treasure"},
	{"path": "res://scenes/rooms/room_shop.tscn", "name": "c8_shop"},
	{"path": "res://scenes/rooms/room_fountain.tscn", "name": "c8_fountain"},
	{"path": "res://scenes/rooms/room_boss.tscn", "name": "c8_boss"},
]

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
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
	## Boss 二阶段氛围。
	await Run.change_room("res://scenes/rooms/room_boss.tscn")
	await get_tree().physics_frame
	var boss := run.get_node("RoomHost").get_child(0).get_node_or_null("Boss") as BossController
	if boss != null:
		boss.hp = boss.definition.max_hp * 0.4
		boss.phase2 = true
		boss.phase2_hp = boss.hp
	await get_tree().create_timer(0.5).timeout
	await _capture("c8_boss_phase2")
	run.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE WORLD PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE WORLD FAIL")
		get_tree().quit(1)


func _capture(stem: String) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_failures.append(stem)
		return
	var err := img.save_png("%s/%s.png" % [OUT_DIR, stem])
	print("SHOT %s err=%d" % [stem, err])
	if err != OK:
		_failures.append(stem)
