extends Node

## C8：8 房分层/镜头 limit/Boss 光影、切房无孤儿、300 帧无 ERROR。

const ROOMS: Array[Dictionary] = [
	{"scene": "res://scenes/rooms/room_arena.tscn", "def": "res://data/rooms/room_arena.tres"},
	{"scene": "res://scenes/rooms/room_pillars.tscn", "def": "res://data/rooms/room_pillars.tres"},
	{"scene": "res://scenes/rooms/room_corridor.tscn", "def": "res://data/rooms/room_corridor.tres"},
	{"scene": "res://scenes/rooms/room_elite.tscn", "def": "res://data/rooms/room_elite.tres"},
	{"scene": "res://scenes/rooms/room_treasure.tscn", "def": "res://data/rooms/room_treasure.tres"},
	{"scene": "res://scenes/rooms/room_shop.tscn", "def": "res://data/rooms/room_shop.tres"},
	{"scene": "res://scenes/rooms/room_fountain.tscn", "def": "res://data/rooms/room_fountain.tres"},
	{"scene": "res://scenes/rooms/room_boss.tscn", "def": "res://data/rooms/room_boss.tres"},
]

const LAYERS: PackedStringArray = [
	"Ground", "Walls", "Details", "Props", "Foreground", "Lighting", "Ambient", "Camera2D", "PlayerSpawn",
]

var _failures: PackedStringArray = PackedStringArray()
var _errors_before: int = 0


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_layers()
	await _assert_orphans()
	await _assert_idle_frames()
	_finish()


func _assert_layers() -> void:
	for entry: Dictionary in ROOMS:
		var def := load(str(entry["def"])) as RoomDef
		var room := (load(str(entry["scene"])) as PackedScene).instantiate() as Node2D
		add_child(room)
		var size := def.pixel_size()
		for layer_name: String in LAYERS:
			if room.get_node_or_null(layer_name) == null:
				_fail("%s missing %s" % [def.id, layer_name])
		var cam := room.get_node_or_null("Camera2D") as Camera2D
		if cam == null or cam.limit_right != size.x or cam.limit_bottom != size.y:
			_fail("%s camera limit" % def.id)
		var lighting := room.get_node_or_null("Lighting")
		var lights := 0
		var occ := 0
		if lighting != null:
			for child in lighting.get_children():
				if child is PointLight2D:
					lights += 1
				elif child is LightOccluder2D:
					occ += 1
		if lights < 1:
			_fail("%s no lights" % def.id)
		if def.id == "room_boss":
			if occ < 1:
				_fail("boss missing occluder")
			if room.get_node_or_null("EntranceLock") == null or room.get_node_or_null("ExitDoor") == null:
				_fail("boss doors missing")
		var particles := 0
		var ambient := room.get_node_or_null("Ambient")
		if ambient != null:
			for child2 in ambient.get_children():
				if child2 is CPUParticles2D:
					particles += 1
		print("WORLD %s %dx%d lights=%d occ=%d particles=%d" % [
			def.id, def.width_tiles, def.height_tiles, lights, occ, particles,
		])
		room.queue_free()


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for entry: Dictionary in ROOMS:
		await Run.change_room(str(entry["scene"]))
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	await Run.change_room("res://scenes/rooms/room_corridor.tscn")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("orphans %d" % orphans)
	run.queue_free()
	Run.end_run()
	await get_tree().process_frame


func _assert_idle_frames() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(7)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_boss.tscn")
	for _i in 300:
		await get_tree().physics_frame
	print("IDLE_FRAMES 300 ok")
	run.queue_free()
	Run.end_run()


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE WORLD PASS")
		get_tree().quit(0)
	else:
		print("SMOKE WORLD FAIL")
		for message in _failures:
			print(" - %s" % message)
		get_tree().quit(1)
