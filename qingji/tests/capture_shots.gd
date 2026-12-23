extends Node

## 非 headless 验收截图工具。不改玩法；只读写 res://tests/out/。

const OUT_DIR := "res://tests/out"

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	if not _ensure_out_dir():
		_fail("cannot create %s" % OUT_DIR)
		_finish()
		return
	await _shot_hub()
	if not _failures.is_empty():
		_finish()
		return
	await _shot_run_sequence()
	_finish()


func _ensure_out_dir() -> bool:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	var err := DirAccess.make_dir_recursive_absolute(abs_out)
	return err == OK or DirAccess.open(OUT_DIR) != null


func _shot_hub() -> void:
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await _wait_frames(8)
	await _capture("hub")
	hub.queue_free()
	await get_tree().process_frame


func _shot_run_sequence() -> void:
	Run.end_run()
	Run.start_run(42)
	var run_root := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run_root)
	await Run.wait_until_idle()
	await get_tree().create_timer(1.0).timeout
	await _capture("floor1_idle")

	var player := Run.bound_player()
	if player == null:
		_fail("run player missing after floor1")
		return
	player.hp = 9999.0
	player.max_hp = 9999.0
	## 清敌会触发清房奖励并暂停，截图工具关掉自动奖励。
	Run.auto_reward = false
	await _clear_room_enemies()
	if Run.reward_open:
		Run.choose_reward(0)
	get_tree().paused = false

	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	player.facing = Vector2.RIGHT
	player.set_facing(Vector2.RIGHT)
	dummy.global_position = player.global_position + Vector2(28, 0)
	run_root.add_child(dummy)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _tap("light_attack")
	if not await _wait_hits(dummy, 1, 90):
		_fail("light hit did not land hits=%d" % dummy.hits)
	else:
		await _capture("light_hit")

	await _wait_player_idle(player)
	Input.action_press("move_right")
	await get_tree().physics_frame
	await _tap("dash")
	var dashed := false
	for _i in 30:
		if player.is_dashing():
			await _capture("dash")
			dashed = true
			break
		await get_tree().physics_frame
	Input.action_release("move_right")
	if not dashed:
		_fail("dash frame not reached")

	await Run.change_room("res://scenes/rooms/room_boss.tscn")
	await Run.wait_until_idle()
	await _wait_frames(6)
	await _capture("boss")

	Run.grant_skill("sk_whirl", 0)
	if not Run.try_cast(0):
		_fail("skill cast failed")
	else:
		await _wait_frames(3)
		await _capture("skill")

	_release_inputs()
	Run.end_run()


func _clear_room_enemies() -> void:
	var host := get_tree().get_first_node_in_group("room_host")
	if host == null or host.get_child_count() == 0:
		return
	var room: Node = host.get_child(host.get_child_count() - 1)
	var victims: Array[Node] = []
	_collect_enemies(room, victims)
	for enemy: Node in victims:
		if is_instance_valid(enemy):
			enemy.queue_free()
	await get_tree().process_frame


func _collect_enemies(node: Node, found: Array[Node]) -> void:
	if node is EnemyController or node is BossController:
		found.append(node)
	for child: Node in node.get_children():
		_collect_enemies(child, found)


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var tex := get_viewport().get_texture()
	if tex == null:
		_fail("viewport texture null for %s" % name)
		return
	var image := tex.get_image()
	if image == null:
		_fail("viewport image null for %s" % name)
		return
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := image.save_png(path)
	if err != OK:
		_fail("save_png %s failed err=%d" % [path, err])
		return
	print("SHOT %s" % path)


func _tap(action: String) -> void:
	Input.action_release(action)
	await get_tree().physics_frame
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)


func _wait_hits(dummy: TrainingDummy, count: int, timeout: int) -> bool:
	for _i in timeout:
		if dummy.hits >= count:
			return true
		await get_tree().physics_frame
	return false


func _wait_player_idle(player: PlayerController) -> void:
	for _i in 120:
		if not player.is_attacking() and not player.is_dashing():
			return
		await get_tree().physics_frame


func _wait_frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _release_inputs() -> void:
	for action: String in ["light_attack", "dash", "move_right", "move_left", "move_up", "move_down", "skill_1"]:
		if InputMap.has_action(action):
			Input.action_release(action)


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)
	print(_failures[_failures.size() - 1])


func _finish() -> void:
	_release_inputs()
	if _failures.is_empty():
		print("CAPTURE SHOTS PASS")
		get_tree().quit(0)
		return
	print("CAPTURE SHOTS FAIL")
	get_tree().quit(1)
