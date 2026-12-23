extends Node

## H5：区1 新内容——新行为、可破坏物不清房、机关伤害、Boss 碎柱、同 seed、ORPHANS。

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	await _assert_new_behaviors()
	await _assert_breakables()
	await _assert_hazards()
	await _assert_boss_pillar()
	await _assert_seed()
	await _assert_idle_and_orphans()
	_finish()


func _assert_new_behaviors() -> void:
	Run.end_run()
	Run.start_run(21)
	var player := _make_player(Vector2.ZERO)
	player.start_invuln_frames(9999)
	for id in ["bramble_hound", "spear_militia", "bramble_captain"]:
		var e := _spawn(id, Vector2(120, 0), true)
		var ok := false
		if id == "spear_militia":
			ok = await _wait(func() -> bool: return e.shot_count >= 1, 400)
		else:
			ok = await _wait(func() -> bool: return e.swing_count >= 1, 400)
		print("BEHAVIOR %s ok=%s swings=%d shots=%d" % [id, str(ok), e.swing_count, e.shot_count])
		if not ok:
			_fail("%s behavior did not trigger" % id)
		for n in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(n):
				n.queue_free()
		get_tree().call_group("enemy_projectile", "queue_free")
		await get_tree().physics_frame
	player.queue_free()
	Run.end_run()


func _assert_breakables() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var host := run.get_node("RoomHost")
	var room: Node = host.get_child(0)
	## 确保有可破坏物
	if room.get_node_or_null("Breakables") == null:
		preload("res://scripts/rooms/room_hazards.gd").setup(room, "room_arena")
		await get_tree().physics_frame
	var breakables := get_tree().get_nodes_in_group("breakables")
	if breakables.is_empty():
		_fail("no breakables spawned")
		run.queue_free()
		Run.end_run()
		return
	var cleared_before := int(Run.run_stats.get("rooms_cleared", 0))
	var kills_before := int(Run.run_stats.get("kills", 0))
	var b: Node = breakables[0]
	if b.is_in_group("enemies"):
		_fail("breakable wrongly in enemies group")
	var before_sigils := Run.sigils
	var before_hp := 0.0
	var ply := Run.bound_player()
	if ply != null:
		before_hp = ply.hp
	b.call("receive_hit", 999.0, 0.0, Vector2.RIGHT)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if int(Run.run_stats.get("rooms_cleared", 0)) != cleared_before:
		_fail("breaking prop cleared the room")
	if int(Run.run_stats.get("kills", 0)) != kills_before:
		_fail("breaking prop counted as kill")
	var gained := Run.sigils > before_sigils or (ply != null and ply.hp > before_hp)
	print("BREAKABLE loot=%s sigils %d→%d" % [str(gained), before_sigils, Run.sigils])
	if not gained:
		_fail("breakable dropped nothing")
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_hazards() -> void:
	Run.end_run()
	Run.start_run(7)
	var room := Node2D.new()
	add_child(room)
	var player := _make_player(Vector2(100, 100))
	player.add_to_group("run_player")
	var Brazier = load("res://scripts/rooms/hazard_brazier.gd")
	var brazier = Brazier.new()
	brazier.position = Vector2(100, 100)
	room.add_child(brazier)
	## 强制进入喷射
	brazier.set("_phase", "warn")
	brazier.set("_left", 1)
	var hp0 := player.hp
	var hit := false
	for _i in 80:
		await get_tree().physics_frame
		if player.hp < hp0:
			hit = true
			break
	print("BRAZIER hit=%s dmg=%.1f" % [str(hit), hp0 - player.hp])
	if not hit:
		_fail("brazier did not damage player")
	var Brick = load("res://scripts/rooms/hazard_falling_brick.gd")
	var brick = Brick.new()
	brick.position = Vector2(200, 100)
	room.add_child(brick)
	player.global_position = Vector2(200, 100)
	await get_tree().physics_frame
	brick.set("_phase", "warn")
	brick.set("_left", 1)
	brick.set("_armed", true)
	var hp1 := player.hp
	var brick_hit := false
	for _i in 50:
		await get_tree().physics_frame
		if player.hp < hp1 or str(brick.get("_phase")) == "spent":
			brick_hit = player.hp < hp1
			break
	print("BRICK phase=%s hit=%s" % [str(brick.get("_phase")), str(brick_hit)])
	if str(brick.get("_phase")) == "idle" or str(brick.get("_phase")) == "warn":
		_fail("falling brick did not progress past warn")
	player.queue_free()
	room.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_boss_pillar() -> void:
	Run.end_run()
	Run.start_run(6)
	var room := (load("res://scenes/rooms/room_boss.tscn") as PackedScene).instantiate()
	add_child(room)
	await get_tree().physics_frame
	var boss := room.get_node("Boss") as BossController
	boss.debug_execute("pillar")
	var ok := false
	for _i in 200:
		if boss.finished_moves.has("pillar"):
			ok = true
			break
		await get_tree().physics_frame
	print("BOSS_PILLAR ok=%s drops=%d startup=%s" % [str(ok), boss.pillar_drops, boss.startup_text("pillar")])
	if not ok or boss.pillar_drops < 1:
		_fail("boss pillar move failed")
	if int(boss.startup_text("pillar")) < 15:
		_fail("boss pillar startup too short")
	## 场地可破坏柱
	var pillars := 0
	for n in get_tree().get_nodes_in_group("breakables"):
		pillars += 1
	print("BOSS_BREAKABLES %d" % pillars)
	room.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_seed() -> void:
	Run.start_run(55)
	var a := Run.map_canonical()
	Run.start_run(55)
	var b := Run.map_canonical()
	if a != b:
		_fail("same seed map diverged in content smoke")
	## 波次计划一致
	Run.start_run(55)
	var run := _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	var waves: Node = run.get_node("RoomHost").get_child(0).get_node_or_null("WaveController")
	var plan_a: Array = waves.call("plan_snapshot") if waves else []
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame
	Run.start_run(55)
	run = _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	waves = run.get_node("RoomHost").get_child(0).get_node_or_null("WaveController")
	var plan_b: Array = waves.call("plan_snapshot") if waves else []
	if str(plan_a) != str(plan_b):
		_fail("wave plan diverged same seed")
	print("SEED wave plan ok size=%d" % plan_a.size())
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_idle_and_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(3)
	var run := _mount_run()
	await Run.wait_until_idle()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for _i in 300:
		await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d IDLE_300" % orphans)
	if orphans != 0:
		_fail("orphans %d" % orphans)
	run.queue_free()
	Run.end_run()


func _spawn(id: String, at: Vector2, ai: bool) -> EnemyController:
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = load("res://data/enemies/%s.tres" % id) as EnemyDef
	enemy.ai_enabled = ai
	enemy.position = at
	add_child(enemy)
	return enemy


func _make_player(at: Vector2) -> PlayerController:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = at
	player.hp = 5000.0
	player.max_hp = 5000.0
	add_child(player)
	return player


func _mount_run() -> Node:
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	return run


func _wait(pred: Callable, timeout: int) -> bool:
	for _i in timeout:
		if pred.call():
			return true
		await get_tree().physics_frame
	return false


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	get_tree().paused = false
	if _failures.is_empty():
		print("SMOKE CONTENT PASS")
		get_tree().quit(0)
	else:
		print("SMOKE CONTENT FAIL")
		for m in _failures:
			print(" - %s" % m)
		get_tree().quit(1)
