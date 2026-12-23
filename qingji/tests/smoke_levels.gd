extends Node

## C7→H4：宝箱/商店/事件 + 选门 + continue_to_next_floor（出度第 0 边）。

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	await _assert_treasure()
	await _assert_shop()
	await _assert_event()
	await _assert_route()
	await _assert_continue_api()
	await _assert_seed()
	await _assert_orphans()
	await _assert_walk_to_boss()
	_finish()


func _assert_treasure() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(11)
	var run := _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_treasure.tscn")
	await get_tree().physics_frame
	var door := get_tree().get_first_node_in_group("continue_door") as CanvasItem
	if door != null and door.visible:
		_fail("treasure door visible before open")
	var host := run.get_node("RoomHost")
	var room: Node = host.get_child(0)
	var chest := room.get_node_or_null("TreasureChest")
	if chest == null:
		_fail("treasure chest missing")
		run.queue_free()
		Run.end_run()
		return
	var before_relics: int = Run.held_relic_ids().size()
	chest.call("_open")
	await get_tree().physics_frame
	if Run.held_relic_ids().size() <= before_relics and _levels().treasure_give_relic:
		_fail("treasure did not grant relic")
	if door == null or not door.visible:
		_fail("treasure door not shown after open")
	print("TREASURE relics=%d door=%s" % [Run.held_relic_ids().size(), str(door.visible if door else false)])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_shop() -> void:
	Run.end_run()
	Meta.wipe_memory()
	var meta_before: int = Meta.sigil
	Run.auto_reward = false
	Run.start_run(22)
	var run := _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_shop.tscn")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var host := run.get_node("RoomHost")
	var stall := host.get_child(0).get_node_or_null("ShopStall")
	if stall == null:
		_fail("shop stall missing")
		run.queue_free()
		Run.end_run()
		return
	var goods: Array = stall.call("goods_snapshot")
	## 回血常驻 + 2 个随机栏（遗物/属性/祝福/战意池）。
	if goods.size() != 3:
		_fail("shop goods %d want 3" % goods.size())
	if str(goods[0].get("id", "")) != "heal":
		_fail("shop first good not heal")
	Run.sigils = 400
	var spent := 0
	for i in mini(3, goods.size()):
		var cost_i := int(goods[i]["cost"])
		if not bool(stall.call("buy", i)):
			_fail("shop buy%d failed" % i)
		spent += cost_i
		if Run.sigils != 400 - spent:
			_fail("shop sigils after buy%d %d" % [i, Run.sigils])
	var expect := 400 - spent
	if Run.sigils != expect:
		_fail("shop sigils after all %d want %d" % [Run.sigils, expect])
	## 不能买成负数 / 已购再买失败。
	if bool(stall.call("buy", 0)):
		_fail("shop rebought item0")
	Run.sigils = 1
	if bool(stall.call("buy", 0)):
		_fail("shop bought with insufficient sigils")
	if Run.sigils != 1:
		_fail("shop went negative or changed on fail")
	## 结算入账按剩余徽记。
	var remaining := Run.sigils
	Run.show_result(false)
	await get_tree().process_frame
	Run.dismiss_result()
	if Meta.sigil < meta_before + remaining:
		_fail("bank remaining sigils mismatch meta=%d remaining=%d" % [Meta.sigil, remaining])
	print("SHOP goods=3 remain=%d meta=%d" % [remaining, Meta.sigil])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_event() -> void:
	## 选项 0 回血
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(33)
	var run := _mount_run()
	await Run.wait_until_idle()
	var player := Run.bound_player()
	player.hp = 80.0
	await Run.change_room("res://scenes/rooms/room_fountain.tscn")
	await get_tree().physics_frame
	var panel: Node = run.get_node("RoomHost").get_child(0).get_node_or_null("EventPanel")
	if panel == null:
		_fail("event panel missing")
		run.queue_free()
		Run.end_run()
		return
	## 强制经典泉边事件，避免内容池随机破坏断言
	panel.call("force_event", {
		"id": "spring_rest",
		"title": "泉边低语",
		"body": "泉水波动。",
		"choice0": "回血休整",
		"choice1": "受伤换遗物",
		"kind": "heal_vs_relic",
	})
	panel.call("choose", 0)
	await get_tree().physics_frame
	if player.hp <= 80.0:
		_fail("event heal did not apply hp=%s" % player.hp)
	var door := get_tree().get_first_node_in_group("continue_door") as CanvasItem
	if door == null or not door.visible:
		_fail("event door after choice0")
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame
	## 选项 1 受伤换遗物
	Run.auto_reward = false
	Run.start_run(34)
	run = _mount_run()
	await Run.wait_until_idle()
	player = Run.bound_player()
	player.hp = 100.0
	var before := Run.held_relic_ids().size()
	await Run.change_room("res://scenes/rooms/room_fountain.tscn")
	await get_tree().physics_frame
	panel = run.get_node("RoomHost").get_child(0).get_node_or_null("EventPanel")
	panel.call("force_event", {
		"id": "spring_rest",
		"title": "泉边低语",
		"body": "泉水波动。",
		"choice0": "回血休整",
		"choice1": "受伤换遗物",
		"kind": "heal_vs_relic",
	})
	panel.call("choose", 1)
	await get_tree().physics_frame
	if player.hp >= 100.0:
		_fail("event risk did not cost hp")
	if Run.held_relic_ids().size() <= before:
		_fail("event risk did not grant relic")
	print("EVENT heal_ok risk_ok")
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_route() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	## 造一个已清房状态并请求选门。
	Run.call("_set_door", true)
	var next_opts: Array = Run.current_door_options()
	if next_opts.size() < 2:
		_fail("entrance doors <2 got %d" % next_opts.size())
		run.queue_free()
		Run.end_run()
		return
	var want_type := str((next_opts[1] as Dictionary)["type"])
	Run.request_next_floor()
	await get_tree().process_frame
	var picker := get_tree().get_first_node_in_group("route_picker") as RoutePicker
	if picker == null:
		picker = get_tree().root.find_child("RoutePicker", true, false) as RoutePicker
	if picker == null:
		_fail("route picker missing")
		run.queue_free()
		Run.end_run()
		return
	picker.pick(1)
	await Run.wait_until_idle()
	if Run.rooms_visited != 2:
		_fail("route pick rooms_visited %d" % Run.rooms_visited)
	if str(Run.current_room.get("type", "")) != want_type:
		_fail("route pick type %s want %s" % [Run.current_room.get("type", ""), want_type])
	print("ROUTE room2 type=%s" % Run.current_room.get("type", ""))
	## 从商店（Boss 前驱）进 Boss
	var shop_id := ""
	for id in Run.region_graph.get("nodes", {}).keys():
		if str((Run.region_graph["nodes"][id] as Dictionary).get("type", "")) == "shop":
			shop_id = str(id)
			break
	if shop_id.is_empty():
		_fail("no shop node for boss route")
	else:
		await Run.enter_room(shop_id)
		await Run.wait_until_idle()
		Run.call("_set_door", true)
		## 选指向 Boss 的门
		var doors: Array = Run.current_door_options()
		var boss_idx := -1
		for i in doors.size():
			if str((doors[i] as Dictionary).get("type", "")) == "boss":
				boss_idx = i
				break
		if boss_idx < 0:
			_fail("shop has no boss door")
		elif doors.size() == 1:
			await Run.request_next_floor()
			await Run.wait_until_idle()
		else:
			Run.request_next_floor()
			await get_tree().process_frame
			picker = get_tree().get_first_node_in_group("route_picker") as RoutePicker
			if picker == null:
				picker = get_tree().root.find_child("RoutePicker", true, false) as RoutePicker
			if picker == null:
				await Run.enter_door(boss_idx)
			else:
				picker.pick(boss_idx)
			await Run.wait_until_idle()
		if str(Run.current_room.get("type", "")) != "boss":
			_fail("shop to boss got type=%s" % Run.current_room.get("type", ""))
		else:
			print("ROUTE boss ok")
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_continue_api() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var opts: Array = Run.current_door_options()
	if opts.is_empty():
		_fail("continue_api no doors")
		run.queue_free()
		Run.end_run()
		return
	var opt0 := str((opts[0] as Dictionary)["type"])
	await Run.continue_to_next_floor()
	await Run.wait_until_idle()
	if Run.rooms_visited != 2 or str(Run.current_room.get("type", "")) != opt0:
		_fail("continue_to_next_floor not door0 got %s want %s" % [Run.current_room.get("type", ""), opt0])
	print("CONTINUE_API door0=%s" % opt0)
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_seed() -> void:
	var a := await _shop_relic_for_seed(55)
	var b := await _shop_relic_for_seed(55)
	var c := await _shop_relic_for_seed(77)
	if a != b:
		_fail("same seed shop relic differ %s %s" % [a, b])
	if a == c:
		## 再试几个
		var differed := false
		for s in [3, 9, 100]:
			if await _shop_relic_for_seed(s) != a:
				differed = true
				break
		if not differed:
			_fail("shop relic never differs by seed")
	print("SEED shop a=%s c=%s" % [a, c])


func _shop_relic_for_seed(seed_value: int) -> String:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(seed_value)
	var run := _mount_run()
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_shop.tscn")
	await get_tree().physics_frame
	var stall: Node = run.get_node("RoomHost").get_child(0).get_node_or_null("ShopStall")
	var goods: Array = stall.call("goods_snapshot") if stall else []
	var relic := ""
	if goods.size() >= 2:
		relic = str(goods[1].get("relic_id", ""))
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame
	return relic


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var paths: Array[String] = [
		"res://scenes/rooms/room_treasure.tscn",
		"res://scenes/rooms/room_shop.tscn",
		"res://scenes/rooms/room_fountain.tscn",
		"res://scenes/rooms/room_arena.tscn",
		"res://scenes/rooms/room_elite.tscn",
		"res://scenes/rooms/room_corridor.tscn",
		"res://scenes/rooms/room_pillars.tscn",
		"res://scenes/rooms/room_boss.tscn",
		"res://scenes/rooms/room_shop.tscn",
		"res://scenes/rooms/room_treasure.tscn",
	]
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for path in paths:
		await Run.change_room(path)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("orphans %d" % orphans)
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_walk_to_boss() -> void:
	## 自动：沿出度第 0 边走到 Boss（替代旧 7 层）。
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := _mount_run()
	await Run.wait_until_idle()
	var hops := 0
	while hops < 16 and str(Run.current_room.get("type", "")) != "boss":
		hops += 1
		await _force_clear_current(run)
		if str(Run.current_room.get("type", "")) == "boss":
			break
		if Run.current_door_options().is_empty():
			_fail("walk stuck at %s" % Run.room_node_id)
			break
		await Run.continue_to_next_floor()
		await Run.wait_until_idle()
	if str(Run.current_room.get("type", "")) != "boss":
		_fail("walk_to_boss end floor=%d type=%s" % [Run.floor, Run.current_room.get("type", "")])
	print("WALK_BOSS ok hops=%d rooms=%d route=%s" % [hops, Run.rooms_visited, str(Run.route_taken)])
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _force_clear_current(run: Node) -> void:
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
	## 战斗：清掉敌人 / 波次。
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
	if not bool(Run.get("_cleared")) and room.get_node_or_null("ShopStall") != null:
		## 商店应已 deferred 清房。
		await get_tree().physics_frame
		await get_tree().physics_frame


func _mount_run() -> Node:
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	return run


func _levels() -> LevelsConfig:
	var cfg := load("res://data/config/levels.tres") as LevelsConfig
	return cfg if cfg != null else LevelsConfig.new()


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	get_tree().paused = false
	if _failures.is_empty():
		print("SMOKE LEVELS PASS")
		get_tree().quit(0)
	else:
		print("SMOKE LEVELS FAIL")
		for message in _failures:
			print(" - %s" % message)
		get_tree().quit(1)
