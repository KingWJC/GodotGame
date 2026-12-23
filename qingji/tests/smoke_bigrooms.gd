extends Node

## H3：doc/21 大档尺寸、相机 limit、连通性、大房滚动/小房居中、切房 ORPHANS、300 帧。

const DEFS: Array[Dictionary] = [
	{"scene": "res://scenes/rooms/room_arena.tscn", "def": "res://data/rooms/room_arena.tres", "w": 40, "h": 24, "mode": "follow"},
	{"scene": "res://scenes/rooms/room_pillars.tscn", "def": "res://data/rooms/room_pillars.tres", "w": 36, "h": 22, "mode": "follow"},
	{"scene": "res://scenes/rooms/room_corridor.tscn", "def": "res://data/rooms/room_corridor.tres", "w": 20, "h": 36, "mode": "follow"},
	{"scene": "res://scenes/rooms/room_elite.tscn", "def": "res://data/rooms/room_elite.tres", "w": 40, "h": 24, "mode": "follow"},
	{"scene": "res://scenes/rooms/room_treasure.tscn", "def": "res://data/rooms/room_treasure.tres", "w": 24, "h": 14, "mode": "center"},
	{"scene": "res://scenes/rooms/room_shop.tscn", "def": "res://data/rooms/room_shop.tres", "w": 24, "h": 14, "mode": "center"},
	{"scene": "res://scenes/rooms/room_fountain.tscn", "def": "res://data/rooms/room_fountain.tres", "w": 24, "h": 14, "mode": "center"},
	{"scene": "res://scenes/rooms/room_boss.tscn", "def": "res://data/rooms/room_boss.tres", "w": 48, "h": 30, "mode": "follow"},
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

const LayoutScript = preload("res://scripts/rooms/room_layout.gd")

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_sizes_and_layouts()
	await _assert_camera_scroll()
	await _assert_orphans()
	await _assert_idle()
	_finish()


func _assert_sizes_and_layouts() -> void:
	for entry: Dictionary in DEFS:
		var def := load(str(entry["def"])) as RoomDef
		if def == null:
			_fail("missing %s" % entry["def"])
			continue
		if def.width_tiles != int(entry["w"]) or def.height_tiles != int(entry["h"]):
			_fail("%s size %dx%d want %dx%d" % [def.id, def.width_tiles, def.height_tiles, entry["w"], entry["h"]])
		if def.camera_mode != str(entry["mode"]):
			_fail("%s camera_mode %s want %s" % [def.id, def.camera_mode, entry["mode"]])
		var variants: PackedStringArray = LayoutScript.list_variants(def.id)
		if variants.size() < 3:
			_fail("%s layouts %d < 3" % [def.id, variants.size()])
		for v: String in variants:
			var layout = LayoutScript.load_layout(def.id, v)
			if layout == null:
				_fail("load %s/%s" % [def.id, v])
				continue
			if layout.width != def.width_tiles or layout.height != def.height_tiles:
				_fail("%s/%s layout size" % [def.id, v])
			if not layout.connectivity_ok():
				_fail("%s/%s connectivity" % [def.id, v])
			## 战斗类站位数量
			if def.type in ["combat", "elite", "boss"] or def.id.begins_with("room_arena") or def.id.begins_with("room_pillars") or def.id.begins_with("room_corridor"):
				if layout.enemy_cells.size() < 1 and def.id != "room_treasure":
					pass
				if def.id in ["room_arena", "room_pillars", "room_corridor", "room_elite"]:
					if layout.enemy_cells.size() < 6:
						_fail("%s/%s enemy spots %d < 6" % [def.id, v, layout.enemy_cells.size()])
		var room := (load(str(entry["scene"])) as PackedScene).instantiate() as Node2D
		add_child(room)
		var cam := room.get_node_or_null("Camera2D") as Camera2D
		var size := def.pixel_size()
		if cam == null or cam.limit_right != size.x or cam.limit_bottom != size.y:
			_fail("%s camera limit" % def.id)
		print("BIG %s %dx%d cam=%d,%d mode=%s" % [
			def.id, def.width_tiles, def.height_tiles,
			cam.limit_right if cam else -1, cam.limit_bottom if cam else -1, def.camera_mode,
		])
		room.queue_free()


func _assert_camera_scroll() -> void:
	## 大房 follow：移动后相机应离开初始中心；小房 center 保持中心。
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(55)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	if Run.reward_open:
		Run.choose_reward(0)
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await get_tree().physics_frame
	var host := run.get_node("RoomHost")
	var room: Node2D = host.get_child(0)
	var cam := room.get_node_or_null("Camera2D") as Camera2D
	var player := get_tree().get_first_node_in_group("run_player") as Node2D
	if cam == null or player == null:
		_fail("arena missing cam/player")
		run.queue_free()
		Run.end_run()
		return
	var start_cam := cam.global_position
	player.global_position = Vector2(1100, 600)
	for _i in 45:
		await get_tree().physics_frame
	var moved := cam.global_position.distance_to(start_cam)
	print("BIG cam scroll delta=%.1f start=%s now=%s" % [moved, start_cam, cam.global_position])
	if moved < 40.0:
		_fail("large room camera did not scroll (delta=%.1f)" % moved)
	## limit 内
	if cam.global_position.x < 0 or cam.global_position.y < 0:
		_fail("camera outside limit negative")
	if cam.global_position.x > float(cam.limit_right) or cam.global_position.y > float(cam.limit_bottom):
		_fail("camera outside limit positive")

	await Run.change_room("res://scenes/rooms/room_treasure.tscn")
	await get_tree().physics_frame
	await get_tree().physics_frame
	room = host.get_child(0)
	cam = room.get_node_or_null("Camera2D") as Camera2D
	var def := load("res://data/rooms/room_treasure.tres") as RoomDef
	var center := Vector2(def.pixel_size()) * 0.5
	if cam.global_position.distance_to(center) > 8.0:
		_fail("treasure camera not centered %.1f" % cam.global_position.distance_to(center))
	else:
		print("BIG treasure center ok")
	run.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(88)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	if Run.reward_open:
		Run.choose_reward(0)
	var host := run.get_node("RoomHost")
	for path: String in SWITCH_PATHS:
		await Run.change_room(path)
		if Run.reward_open:
			Run.choose_reward(0)
		await get_tree().physics_frame
	if host.get_child_count() != 1:
		_fail("RoomHost children=%d" % host.get_child_count())
	print("BIG orphans host=%d switches=%d" % [host.get_child_count(), SWITCH_PATHS.size()])
	run.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_idle() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(11)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	for _i in 300:
		await get_tree().physics_frame
	print("BIG idle 300 ok")
	run.queue_free()
	Run.end_run()


func _fail(msg: String) -> void:
	_failures.append(msg)
	push_error("SMOKE BIGROOMS FAIL: " + msg)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE BIGROOMS PASS")
		get_tree().quit(0)
	else:
		print("SMOKE BIGROOMS FAIL count=%d" % _failures.size())
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
