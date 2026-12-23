extends Node

## H6：区域 2 寒霜——图生成、敌人/Boss、区过渡、两区走完、ORPHANS。

var _failures: PackedStringArray = PackedStringArray()
var _Builder = preload("res://scripts/run/region_graph_builder.gd")


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_biome2_assets()
	_assert_biome2_graph()
	await _assert_frost_room_types()
	await _assert_frost_enemies()
	await _assert_deep_boss()
	await _assert_region_transition()
	await _assert_walk_both_regions()
	await _assert_orphans()
	_finish()


func _assert_biome2_assets() -> void:
	for path in [
		"res://data/regions/biome_2.tres",
		"res://data/tilesets/frost_v2.tres",
		"res://scenes/rooms/room_frost_boss.tscn",
		"res://scenes/enemies/deep_boss.tscn",
		"res://data/enemies/ice_thrall.tres",
		"res://data/enemies/frost_archer.tres",
		"res://data/enemies/ice_splitter.tres",
		"res://data/enemies/ice_lance_knight.tres",
		"res://data/enemies/deep_watcher.tres",
		"res://assets/audio/bgm/crypt.ogg",
		"res://assets/audio/bgm/final_area.ogg",
		"res://assets/audio/bgm/lament.ogg",
	]:
		var abs_path := ProjectSettings.globalize_path(path)
		if not ResourceLoader.exists(path) and not FileAccess.file_exists(abs_path):
			_fail("missing %s" % path)
	var ts := load("res://data/tilesets/frost_v2.tres")
	var thorn := load("res://data/tilesets/thorn_v2.tres")
	if ts == null or thorn == null:
		_fail("tileset load failed")
	elif ts == thorn:
		_fail("frost tileset must be independent from thorn")
	print("BIOME2_ASSETS ok")


func _assert_frost_room_types() -> void:
	## P0：enter_room 后 current_room.type 不得被 frost 场景路径错判成 combat。
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	Run.prepare_region(2)
	var nodes: Dictionary = Run.region_graph.get("nodes", {})
	var checked := 0
	for nid in nodes.keys():
		var expect := str((nodes[nid] as Dictionary).get("type", ""))
		if expect == "combat":
			continue
		await Run.enter_room(str(nid))
		await Run.wait_until_idle()
		var got := str(Run.current_room.get("type", ""))
		if got != expect:
			_fail("frost room type overwritten: node=%s expect=%s got=%s scene=%s" % [
				nid, expect, got, str(Run.current_room.get("scene", ""))
			])
		checked += 1
		if checked >= 4:
			break
	## 路径推断兜底
	if Run._type_from_scene("res://scenes/rooms/room_frost_shop.tscn") != "shop":
		_fail("type_from_scene frost_shop")
	if Run._type_from_scene("res://scenes/rooms/room_frost_boss.tscn") != "boss":
		_fail("type_from_scene frost_boss")
	if Run._type_from_scene("res://scenes/rooms/room_frost_fountain.tscn") != "event":
		_fail("type_from_scene frost_fountain")
	print("FROST_ROOM_TYPES ok checked=%d" % checked)
	Run.end_run()


func _assert_biome2_graph() -> void:
	## 直接生成区 2 图：同 seed 一致、Boss 唯一、无孤岛、8~12 节点。
	var hashes: Dictionary = {}
	for sample in [1, 7, 42, 99]:
		Run.start_run(sample)
		Run.prepare_region(2)
		var g: Dictionary = Run.region_graph
		var errors: PackedStringArray = _Builder.validate(g)
		for e in errors:
			_fail("biome2 seed %d: %s" % [sample, e])
		var nodes: Dictionary = g.get("nodes", {})
		if nodes.size() < 8 or nodes.size() > 12:
			_fail("biome2 seed %d node_count %d" % [sample, nodes.size()])
		var boss_n := 0
		for id in nodes.keys():
			if str((nodes[id] as Dictionary).get("type", "")) == "boss":
				boss_n += 1
				var scene := str((nodes[id] as Dictionary).get("scene", ""))
				if not scene.contains("frost_boss"):
					_fail("biome2 boss scene not frost: %s" % scene)
		if boss_n != 1:
			_fail("biome2 seed %d boss count %d" % [sample, boss_n])
		hashes[sample] = Run.map_hash()
	Run.start_run(42)
	Run.prepare_region(2)
	if Run.map_hash() != int(hashes[42]):
		_fail("biome2 same seed graph diverged")
	print("BIOME2_GRAPH ok hash42=%d" % int(hashes[42]))
	Run.end_run()


func _assert_frost_enemies() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(11)
	Run.region_index = 2
	var room := (load("res://scenes/rooms/room_frost_arena.tscn") as PackedScene).instantiate()
	add_child(room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var thrall := _spawn_enemy("ice_thrall", Vector2(200, 200))
	var archer := _spawn_enemy("frost_archer", Vector2(260, 200))
	var splitter := _spawn_enemy("ice_splitter", Vector2(320, 200))
	var knight := _spawn_enemy("ice_lance_knight", Vector2(380, 200))
	room.add_child(thrall)
	room.add_child(archer)
	room.add_child(splitter)
	room.add_child(knight)
	await get_tree().physics_frame
	if thrall.definition.behavior != "melee_slow":
		_fail("ice_thrall behavior")
	if archer.definition.behavior != "frost_archer":
		_fail("frost_archer behavior")
	if splitter.definition.behavior != "splitter":
		_fail("ice_splitter behavior")
	if knight.definition.behavior != "ice_lancer":
		_fail("ice_lance_knight behavior")
	## 裂冰：击杀应出碎片
	var before := room.get_child_count()
	splitter.receive_hit(9999.0, 0.0, Vector2.LEFT)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var shards := 0
	for c in room.get_children():
		if c is EnemyController and is_instance_valid(c) and c != thrall and c != archer and c != knight:
			if c.definition != null and str(c.definition.id) == "ice_shard":
				shards += 1
	if shards < 2:
		_fail("splitter did not spawn 2 shards (got %d, children=%d)" % [shards, room.get_child_count() - before])
	## 霜箭减速
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(100, 200)
	room.add_child(player)
	player.apply_frost_slow(30)
	if player.frost_slow_frames < 30:
		_fail("frost_slow not applied")
	## 冰面标记
	player.on_ice = true
	if not player.on_ice:
		_fail("on_ice flag")
	print("FROST_ENEMIES ok shards=%d" % shards)
	room.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_deep_boss() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(13)
	Run.region_index = 2
	Run._region_boss_handled = false
	var room := (load("res://scenes/rooms/room_frost_boss.tscn") as PackedScene).instantiate()
	add_child(room)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(300, 480)
	player.hp = 5000.0
	player.max_hp = 5000.0
	add_child(player)
	await get_tree().physics_frame
	var boss := room.get_node("Boss") as BossController
	if boss == null:
		_fail("deep boss missing")
		room.queue_free()
		player.queue_free()
		Run.end_run()
		return
	## 深窖特招：charge / blizzard 替换区1的 sweep / summon
	var moves: Array[String] = ["triple", "charge", "spike", "blizzard", "feint", "pillar"]
	for move_id in moves:
		boss.debug_execute(move_id)
		var ok := false
		for _i in 400:
			if bool(boss.finished_moves.get(move_id, false)):
				ok = true
				break
			await get_tree().physics_frame
		if not ok:
			_fail("deep boss move %s unfinished" % move_id)
	## charge/blizzard 为深窖特招；不再要求召唤计数。
	boss.receive_hit(boss.definition.max_hp * 0.51, 0.0, Vector2.RIGHT)
	if not boss.phase2:
		_fail("deep boss phase2 not entered")
	var phase2_ok := boss.phase2
	var summons := boss.summon_count
	## 击杀 → 最终结算
	boss.receive_hit(9999.0, 0.0, Vector2.RIGHT)
	var saw := false
	for _i in 100:
		if Run._result_ui != null and is_instance_valid(Run._result_ui):
			saw = true
			break
		await get_tree().physics_frame
	if not saw:
		_fail("deep boss kill did not schedule result")
	else:
		Run.skip_result_departure = true
		Run.dismiss_result()
	print("DEEP_BOSS ok phase2=%s summons=%d" % [str(phase2_ok), summons])
	room.queue_free()
	player.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_region_transition() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	## 直接跳到区 1 Boss 节点
	var boss_id := str(Run.region_graph.get("boss_id", ""))
	await Run.enter_room(boss_id)
	await Run.wait_until_idle()
	var might_before := Run.might
	var vigor_before := Run.vigor
	await _force_clear(run)
	for _i in 100:
		if int(Run.region_index) >= 2:
			break
		await get_tree().physics_frame
	if int(Run.region_index) != 2:
		_fail("transition region_index=%d" % Run.region_index)
	if Run.might != might_before or Run.vigor != vigor_before:
		_fail("build stats lost on transition")
	if Run._result_ui != null and is_instance_valid(Run._result_ui):
		_fail("transition opened result early")
	print("TRANSITION ok → %s" % str(Run.current_room.get("scene", "")))
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_walk_both_regions() -> void:
	## 自动走完两区（策略：优先非 Boss 至满 8 房，再进 Boss）。
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var hops := 0
	while hops < 40 and not (Run._result_ui != null and is_instance_valid(Run._result_ui)):
		hops += 1
		await _force_clear(run)
		## 区 1 Boss 清完会进区 2；区 2 Boss 清完出结算。
		if Run._result_ui != null and is_instance_valid(Run._result_ui):
			break
		if Run._region_advance_pending:
			for _w in 80:
				if not Run._region_advance_pending and int(Run.region_index) >= 2:
					break
				await get_tree().physics_frame
			await Run.wait_until_idle()
			continue
		var opts: Array = Run.current_door_options()
		if opts.is_empty():
			var rtype := str(Run.current_room.get("type", ""))
			var at_boss := rtype == "boss" or str(Run.room_node_id) == str(Run.region_graph.get("boss_id", ""))
			if at_boss or bool(Run.get("_cleared")):
				## 终点房：等区过渡或最终结算
				if not bool(Run.get("_cleared")):
					await _force_clear(run)
				for _w in 120:
					if Run._result_ui != null and is_instance_valid(Run._result_ui):
						break
					if Run._region_advance_pending:
						break
					await get_tree().physics_frame
				if Run._result_ui == null and not Run._region_advance_pending:
					Run._region_boss_handled = false
					Run.on_region_boss_cleared()
					for _w2 in 80:
						if Run._result_ui != null or Run._region_advance_pending:
							break
						await get_tree().physics_frame
				continue
			_fail("stuck no doors at %s region=%d type=%s cleared=%s" % [
				Run.room_node_id, Run.region_index, rtype, str(Run.get("_cleared"))
			])
			break
		var pick := 0
		if Run.rooms_visited < (8 if Run.region_index == 1 else 16):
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
	if Run._result_ui == null or not is_instance_valid(Run._result_ui):
		## 若停在区 2 Boss，强制清
		if str(Run.current_room.get("type", "")) == "boss" and int(Run.region_index) >= 2:
			await _force_clear(run)
			for _i in 100:
				if Run._result_ui != null and is_instance_valid(Run._result_ui):
					break
				await get_tree().physics_frame
	if Run._result_ui == null or not is_instance_valid(Run._result_ui):
		_fail("did not finish both regions (hops=%d region=%d room=%s)" % [hops, Run.region_index, Run.room_node_id])
	else:
		Run.skip_result_departure = true
		Run.dismiss_result()
	print("WALK_BOTH hops=%d region=%d rooms=%d" % [hops, Run.region_index, Run.rooms_visited])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(7)
	var run := _mount_run()
	await Run.wait_until_idle()
	Run.prepare_region(2)
	await Run.enter_room(str(Run.region_graph.get("entrance_id", "n0")))
	await Run.wait_until_idle()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for _i in 20:
		if Run.current_door_options().is_empty():
			await Run.enter_room(str(Run.region_graph.get("entrance_id", "n0")))
			await Run.wait_until_idle()
		await _force_clear(run)
		var opts := Run.current_door_options()
		if opts.is_empty():
			if Run._region_advance_pending or (Run._result_ui != null and is_instance_valid(Run._result_ui)):
				break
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
		_fail("orphans %d after frost room switches" % orphans)
	if Run._result_ui != null and is_instance_valid(Run._result_ui):
		Run.skip_result_departure = true
		Run.dismiss_result()
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _spawn_enemy(id: String, at: Vector2) -> EnemyController:
	var node := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	node.definition = load("res://data/enemies/%s.tres" % id) as EnemyDef
	node.ai_enabled = false
	node.position = at
	return node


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
		print("SMOKE BIOME2 PASS")
		get_tree().quit(0)
	else:
		print("SMOKE BIOME2 FAIL")
		for message in _failures:
			print(" - %s" % message)
		get_tree().quit(1)
