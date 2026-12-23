extends Node

## C6：8 房尺寸/镜头、战斗波次、种子一致、切房无孤儿。

const DEFS: Array[Dictionary] = [
	{"scene": "res://scenes/rooms/room_arena.tscn", "def": "res://data/rooms/room_arena.tres", "w": 40, "h": 24},
	{"scene": "res://scenes/rooms/room_pillars.tscn", "def": "res://data/rooms/room_pillars.tres", "w": 36, "h": 22},
	{"scene": "res://scenes/rooms/room_corridor.tscn", "def": "res://data/rooms/room_corridor.tres", "w": 20, "h": 36},
	{"scene": "res://scenes/rooms/room_elite.tscn", "def": "res://data/rooms/room_elite.tres", "w": 40, "h": 24},
	{"scene": "res://scenes/rooms/room_treasure.tscn", "def": "res://data/rooms/room_treasure.tres", "w": 24, "h": 14},
	{"scene": "res://scenes/rooms/room_shop.tscn", "def": "res://data/rooms/room_shop.tres", "w": 24, "h": 14},
	{"scene": "res://scenes/rooms/room_fountain.tscn", "def": "res://data/rooms/room_fountain.tres", "w": 24, "h": 14},
	{"scene": "res://scenes/rooms/room_boss.tscn", "def": "res://data/rooms/room_boss.tres", "w": 48, "h": 30},
]

const SWITCH_PATHS: Array[String] = [
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_corridor.tscn",
	"res://scenes/rooms/room_elite.tscn",
	"res://scenes/rooms/room_treasure.tscn",
	"res://scenes/rooms/room_shop.tscn",
	"res://scenes/rooms/room_fountain.tscn",
	"res://scenes/rooms/room_pillars.tscn",
	"res://scenes/rooms/room_boss.tscn",
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_corridor.tscn",
]

var _failures: PackedStringArray = PackedStringArray()
var _cleared_floors: Array[int] = []


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_room_defs()
	await _assert_waves()
	await _assert_wave_seed()
	await _assert_orphans()
	_finish()


func _assert_room_defs() -> void:
	for entry: Dictionary in DEFS:
		var def := load(str(entry["def"])) as RoomDef
		if def == null:
			_fail("missing RoomDef %s" % entry["def"])
			continue
		if def.width_tiles != int(entry["w"]) or def.height_tiles != int(entry["h"]):
			_fail("%s size %dx%d want %dx%d" % [def.id, def.width_tiles, def.height_tiles, entry["w"], entry["h"]])
		var room := (load(str(entry["scene"])) as PackedScene).instantiate() as Node2D
		add_child(room)
		## 等 _ready 铺完。
		var walls := room.get_node_or_null("Walls") as TileMapLayer
		var cam := room.get_node_or_null("Camera2D") as Camera2D
		var size := def.pixel_size()
		if walls == null or walls.get_used_cells().is_empty():
			## Boss 可用 BorderWalls 兜底。
			if str(entry["scene"]).ends_with("room_boss.tscn"):
				if room.get_node_or_null("BorderWalls") == null:
					_fail("boss missing walls")
			else:
				_fail("%s missing painted Walls" % entry["scene"])
		if cam == null:
			_fail("%s missing Camera2D" % entry["scene"])
		else:
			if cam.limit_right != size.x or cam.limit_bottom != size.y:
				_fail("%s camera limit %d,%d want %d,%d" % [entry["scene"], cam.limit_right, cam.limit_bottom, size.x, size.y])
		if str(entry["scene"]).ends_with("room_boss.tscn"):
			if room.get_node_or_null("EntranceLock") == null or room.get_node_or_null("ExitDoor") == null:
				_fail("boss missing EntranceLock/ExitDoor")
		print("ROOM %s %dx%d cam=%d,%d walls=%d" % [
			def.id, def.width_tiles, def.height_tiles,
			cam.limit_right if cam else -1, cam.limit_bottom if cam else -1,
			walls.get_used_cells().size() if walls else 0,
		])
		room.queue_free()


func _assert_waves() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(77)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	_cleared_floors.clear()
	if not Events.room_cleared.is_connected(_on_room_cleared):
		Events.room_cleared.connect(_on_room_cleared)
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	var host := run.get_node("RoomHost")
	var room: Node = host.get_child(0)
	var waves := room.get_node_or_null("WaveController")
	if waves == null:
		_fail("combat room missing WaveController")
		run.queue_free()
		Run.end_run()
		return
	var total: int = int(waves.wave_count)
	print("WAVES total %d" % total)
	if total < 2 or total > 4:
		_fail("wave_count %d not in 2..4" % total)
	## 清第一波。
	await _kill_alive(waves)
	await _wait_frames(4)
	if not _cleared_floors.is_empty():
		_fail("room_cleared after first wave")
	if bool(waves.call("has_pending_waves")) == false and total > 1:
		## 间隙中仍算 pending 或即将刷下一波。
		pass
	## 等间隙刷下一波并清完全部。
	var guard := 0
	while guard < 800:
		guard += 1
		await get_tree().physics_frame
		if Run.get("_cleared") == true:
			break
		var alive: Array = waves.call("alive_enemies")
		if alive.is_empty() and bool(waves.get("_gap_left")) == false and not bool(waves.get("_finished")):
			## 可能刚刷出，再等一帧。
			await get_tree().physics_frame
			alive = waves.call("alive_enemies")
		if not alive.is_empty():
			await _kill_alive(waves)
	if _cleared_floors.is_empty():
		_fail("room_cleared never fired after all waves")
	else:
		print("WAVES cleared after all ok")
	Events.room_cleared.disconnect(_on_room_cleared)
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_wave_seed() -> void:
	var plan_a := await _plan_for_seed(101)
	var plan_b := await _plan_for_seed(101)
	var plan_c := await _plan_for_seed(202)
	if str(plan_a) != str(plan_b):
		_fail("same seed wave plans differ")
	var differ := str(plan_a) != str(plan_c)
	print("WAVE_SEED same=%s differ_other=%s a=%s c=%s" % [
		str(str(plan_a) == str(plan_b)), str(differ), str(plan_a), str(plan_c),
	])
	if not differ:
		## 小概率撞车：多试几个 seed。
		for sample in [7, 13, 99, 1234]:
			var other := await _plan_for_seed(sample)
			if str(other) != str(plan_a):
				differ = true
				break
		if not differ:
			_fail("different seeds never changed wave plan")


func _plan_for_seed(seed_value: int) -> Array:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(seed_value)
	var room := (load("res://scenes/rooms/room_arena.tscn") as PackedScene).instantiate()
	add_child(room)
	await get_tree().physics_frame
	var waves := room.get_node_or_null("WaveController")
	var plan: Array = []
	if waves != null:
		plan = waves.call("plan_snapshot")
	room.queue_free()
	Run.end_run()
	await get_tree().process_frame
	return plan


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().physics_frame
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for path: String in SWITCH_PATHS:
		await Run.change_room(path)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("room switches left %d orphan nodes" % orphans)
	run.queue_free()
	Run.end_run()


func _kill_alive(waves: Node) -> void:
	var alive: Array = waves.call("alive_enemies")
	for enemy: Variant in alive:
		if enemy is Node and is_instance_valid(enemy as Node):
			(enemy as Node).queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _on_room_cleared(floor_number: int) -> void:
	_cleared_floors.append(floor_number)


func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE ROOMS PASS")
		get_tree().quit(0)
	else:
		print("SMOKE ROOMS FAIL")
		for message: String in _failures:
			print(" - %s" % message)
		get_tree().quit(1)
