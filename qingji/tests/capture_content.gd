extends Node

## H5 截图 c14_*。

const OUT_DIR := "res://tests/out"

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

	## 新杂兵展示房
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	var host := run.get_node("RoomHost")
	var room: Node = host.get_child(0)
	for child in room.get_children():
		if child is EnemyController:
			child.queue_free()
	await get_tree().physics_frame
	_spawn_show(room, "bramble_hound", Vector2(420, 280))
	_spawn_show(room, "spear_militia", Vector2(520, 300))
	_spawn_show(room, "bramble_captain", Vector2(620, 260))
	await get_tree().create_timer(0.45).timeout
	await _capture("c14_new_mobs")

	await Run.change_room("res://scenes/rooms/room_elite.tscn")
	await get_tree().create_timer(0.4).timeout
	await _capture("c14_elite")

	await Run.change_room("res://scenes/rooms/room_boss.tscn")
	await get_tree().create_timer(0.35).timeout
	await _capture("c14_boss_arena")
	var boss := host.get_child(0).get_node_or_null("Boss") as BossController
	if boss != null:
		boss.debug_execute("pillar")
		await get_tree().create_timer(0.55).timeout
		await _capture("c14_boss_pillar")
		boss.receive_hit(boss.definition.max_hp * 0.55, 0.0, Vector2.RIGHT)
		await get_tree().create_timer(0.4).timeout
		await _capture("c14_boss_phase2")

	run.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE CONTENT PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE CONTENT FAIL")
		get_tree().quit(1)


func _spawn_show(room: Node, id: String, at: Vector2) -> void:
	var e := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	e.definition = load("res://data/enemies/%s.tres" % id) as EnemyDef
	e.ai_enabled = false
	e.position = at
	room.add_child(e)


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
