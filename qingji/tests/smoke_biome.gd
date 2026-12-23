extends Node

## H4：区域房间图——同 seed 一致、连通/配额、门预告、走完区 1、切房 ORPHANS。

var _failures: PackedStringArray = PackedStringArray()
var _Builder = preload("res://scripts/run/region_graph_builder.gd")


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_same_seed()
	_assert_different_seed()
	for sample in [1, 7, 42, 99, 128]:
		Run.start_run(sample)
		_assert_graph(sample)
	await _assert_door_preview()
	await _assert_walk_biome1()
	await _assert_orphans()
	await _assert_idle_frames()
	_finish()


func _assert_same_seed() -> void:
	Run.start_run(42)
	var a := Run.map_canonical()
	var ha := Run.map_hash()
	Run.start_run(42)
	if a != Run.map_canonical() or ha != Run.map_hash():
		_fail("same seed map diverged")
	print("BIOME_HASH 42 %d" % ha)


func _assert_different_seed() -> void:
	Run.start_run(42)
	var base := Run.map_canonical()
	var differed := false
	for s in [1, 2, 3, 7, 11, 99, 100]:
		Run.start_run(s)
		if Run.map_canonical() != base:
			differed = true
			break
	if not differed:
		_fail("different seeds never changed graph")


func _assert_graph(sample: int) -> void:
	var g: Dictionary = Run.region_graph
	if g.is_empty():
		_fail("seed %d empty region_graph" % sample)
		return
	var errors: PackedStringArray = _Builder.validate(g)
	for e in errors:
		_fail("seed %d validate: %s" % [sample, e])
	var nodes: Dictionary = g.get("nodes", {})
	if nodes.size() < 8 or nodes.size() > 12:
		_fail("seed %d node_count %d" % [sample, nodes.size()])
	var counts: Dictionary = {}
	for id in nodes.keys():
		var t := str((nodes[id] as Dictionary).get("type", ""))
		counts[t] = int(counts.get(t, 0)) + 1
	if int(counts.get("boss", 0)) != 1:
		_fail("seed %d boss count %d" % [sample, int(counts.get("boss", 0))])
	if int(counts.get("shop", 0)) < 1:
		_fail("seed %d missing shop" % sample)
	if int(counts.get("elite", 0)) < 1 or int(counts.get("elite", 0)) > 2:
		_fail("seed %d elite count %d" % [sample, int(counts.get("elite", 0))])
	var entrance := str(g.get("entrance_id", ""))
	if _Builder.node_type(g, entrance) != "combat":
		_fail("seed %d entrance not combat" % sample)
	var boss := str(g.get("boss_id", ""))
	if (_Builder.outs_of(g, boss) as Array).size() != 0:
		_fail("seed %d boss has outs" % sample)


func _assert_door_preview() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var opts: Array = Run.current_door_options()
	## 入口未清房时门应锁；强制清房后打开。
	Run.call("_set_door", false)
	if opts.is_empty():
		## 进了入口后才有出度
		pass
	await _force_clear(run)
	opts = Run.current_door_options()
	if opts.size() < 1:
		_fail("entrance has no doors after clear")
		run.queue_free()
		Run.end_run()
		return
	var pick: Dictionary = opts[0]
	var want_type := str(pick.get("type", ""))
	var want_preview := str(pick.get("reward_preview", ""))
	await Run.enter_door(0)
	await Run.wait_until_idle()
	if str(Run.current_room.get("type", "")) != want_type:
		_fail("door preview type mismatch got %s want %s" % [Run.current_room.get("type", ""), want_type])
	var actual_preview := _Builder.node_preview(Run.region_graph, Run.room_node_id)
	if actual_preview != want_preview:
		_fail("door preview text mismatch %s vs %s" % [actual_preview, want_preview])
	print("DOOR_PREVIEW ok type=%s preview=%s" % [want_type, want_preview])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_walk_biome1() -> void:
	## 沿出度第 0 边走到 Boss；至少经过 8 间（含入口）；触发结算。
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var guard := 0
	while guard < 20 and str(Run.current_room.get("type", "")) != "boss":
		guard += 1
		await _force_clear(run)
		if str(Run.current_room.get("type", "")) == "boss":
			break
		var opts: Array = Run.current_door_options()
		if opts.is_empty():
			_fail("stuck without doors at %s" % Run.room_node_id)
			break
		## 未满 8 房时尽量避开 Boss，以满足「最少 8 间」；之后优先 Boss。
		var pick := 0
		if Run.rooms_visited < 8:
			for i in opts.size():
				if str((opts[i] as Dictionary).get("type", "")) != "boss":
					pick = i
					break
		else:
			for i in opts.size():
				if str((opts[i] as Dictionary).get("type", "")) == "boss":
					pick = i
					break
		await Run.enter_door(pick)
		await Run.wait_until_idle()
	if str(Run.current_room.get("type", "")) != "boss":
		_fail("did not reach boss after %d hops floor=%d" % [guard, Run.floor])
	if Run.rooms_visited < 8:
		_fail("visited only %d rooms want >=8" % Run.rooms_visited)
	## H6：清区 1 Boss → 进入区 2（不弹最终结算）。
	var build_before := Run.build_summary()
	var sigils_before := Run.sigils
	await _force_clear(run)
	for _i in 90:
		if int(Run.region_index) >= 2 and not str(Run.room_node_id).is_empty():
			break
		await get_tree().physics_frame
	if int(Run.region_index) < 2:
		_fail("biome1 boss did not advance to region 2 (region=%d)" % Run.region_index)
	elif Run._result_ui != null and is_instance_valid(Run._result_ui):
		_fail("biome1 boss should not open final result")
		Run.skip_result_departure = true
		Run.dismiss_result()
	else:
		if Run.build_summary() != build_before:
			_fail("build lost on region advance")
		if Run.sigils != sigils_before:
			_fail("sigils changed on region advance")
		var scene := str(Run.current_room.get("scene", ""))
		if not scene.contains("frost"):
			_fail("region 2 entrance not frost scene: %s" % scene)
	print("WALK_BIOME1 rooms=%d route=%s → region=%d" % [Run.rooms_visited, str(Run.route_taken), Run.region_index])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(7)
	var run := _mount_run()
	await Run.wait_until_idle()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for _i in 20:
		if Run.current_door_options().is_empty():
			## 跳到有出度的入口再走
			await Run.enter_room(str(Run.region_graph.get("entrance_id", "n0")))
			await Run.wait_until_idle()
		await _force_clear(run)
		var opts := Run.current_door_options()
		if opts.is_empty():
			await Run.enter_room(str(Run.region_graph.get("entrance_id", "n0")))
			await Run.wait_until_idle()
			continue
		await Run.enter_door(_i % opts.size())
		await Run.wait_until_idle()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("orphans %d after 20 room switches" % orphans)
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_idle_frames() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(3)
	var run := _mount_run()
	await Run.wait_until_idle()
	for _i in 300:
		await get_tree().physics_frame
	print("IDLE_300 ok")
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _force_clear(run: Node) -> void:
	var host := run.get_node("RoomHost")
	if host.get_child_count() == 0:
		return
	var room: Node = host.get_child(0)
	var chest := room.get_node_or_null("TreasureChest")
	if chest != null and not bool(chest.get("opened")):
		chest.call("_open")
		await get_tree().physics_frame
		return
	var panel := room.get_node_or_null("EventPanel")
	if panel != null and not bool(panel.get("resolved")):
		panel.call("choose", 0)
		await get_tree().physics_frame
		return
	var waves := room.get_node_or_null("WaveController")
	if waves != null:
		var guard := 0
		while guard < 500 and not bool(Run.get("_cleared")):
			guard += 1
			var alive: Array = waves.call("alive_enemies")
			for e: Variant in alive:
				if e is Node and is_instance_valid(e as Node):
					(e as Node).queue_free()
			await get_tree().physics_frame
		return
	for child in room.get_children():
		if child is EnemyController:
			child.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not bool(Run.get("_cleared")):
		## 商店等：直接标清
		if room.get_node_or_null("ShopStall") != null:
			Run.complete_content_room()
			await get_tree().physics_frame
		elif str(Run.current_room.get("type", "")) == "boss":
			Run.call("_mark_cleared")
			await get_tree().physics_frame


func _mount_run() -> Node:
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	return run


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	get_tree().paused = false
	if _failures.is_empty():
		print("SMOKE BIOME PASS")
		get_tree().quit(0)
	else:
		print("SMOKE BIOME FAIL")
		for message in _failures:
			print(" - %s" % message)
		get_tree().quit(1)
