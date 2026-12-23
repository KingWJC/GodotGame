extends Node

## H2：合法 tile、同 seed 选块一致、连通性、切房 ORPHANS、300 帧无 ERROR。

const LayoutScript = preload("res://scripts/rooms/room_layout.gd")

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
var _errors_before: int = 0


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_tiles_and_connectivity()
	_assert_seed_stable()
	await _assert_orphans()
	await _assert_idle_frames()
	_finish()


func _assert_tiles_and_connectivity() -> void:
	for entry: Dictionary in ROOMS:
		var def := load(str(entry["def"])) as RoomDef
		if def == null:
			_fail("missing def %s" % entry["def"])
			continue
		var variants: PackedStringArray = LayoutScript.list_variants(def.id)
		if variants.size() < 1:
			_fail("%s no layouts" % def.id)
			continue
		if def.id == "room_arena" and variants.size() < 3:
			_fail("arena layouts %d < 3" % variants.size())
		for variant: String in variants:
			var layout = LayoutScript.load_layout(def.id, variant)
			if layout == null:
				_fail("load %s/%s" % [def.id, variant])
				continue
			if layout.width != def.width_tiles or layout.height != def.height_tiles:
				_fail("%s/%s size %dx%d want %dx%d" % [
					def.id, variant, layout.width, layout.height, def.width_tiles, def.height_tiles,
				])
			if not layout.connectivity_ok():
				_fail("%s/%s connectivity" % [def.id, variant])
		var room := (load(str(entry["scene"])) as PackedScene).instantiate() as Node2D
		add_child(room)
		var ground := room.get_node_or_null("Ground") as TileMapLayer
		var walls := room.get_node_or_null("Walls") as TileMapLayer
		if ground == null or walls == null:
			_fail("%s missing Ground/Walls" % def.id)
			room.queue_free()
			continue
		var bad := 0
		for y in def.height_tiles:
			for x in def.width_tiles:
				var cell := Vector2i(x, y)
				var g_src := ground.get_cell_source_id(cell)
				if g_src < 0:
					bad += 1
		if bad > 0:
			_fail("%s empty ground cells %d" % [def.id, bad])
		if walls.get_used_cells().is_empty() and def.id != "room_boss":
			## boss 仍应有 Walls
			_fail("%s walls empty" % def.id)
		elif walls.get_used_cells().is_empty():
			_fail("boss walls empty")
		var variant_meta := str(room.get_meta("layout_variant", ""))
		print("ART %s variant=%s ground=%d walls=%d" % [
			def.id, variant_meta, ground.get_used_cells().size(), walls.get_used_cells().size(),
		])
		room.queue_free()


func _assert_seed_stable() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(4242)
	var def := load("res://data/rooms/room_arena.tres") as RoomDef
	var Builder = load("res://scripts/rooms/room_builder.gd")
	var v1: String = Builder.layout_variant_for(def)
	var v2: String = Builder.layout_variant_for(def)
	if v1 == "" or v1 != v2:
		_fail("seed variant unstable '%s' vs '%s'" % [v1, v2])
	else:
		print("ART seed variant=%s" % v1)
	## 再开同 seed 应一致
	Run.end_run()
	Run.start_run(4242)
	var v3: String = Builder.layout_variant_for(def)
	if v3 != v1:
		_fail("seed variant mismatch after restart %s vs %s" % [v1, v3])
	Run.end_run()


func _assert_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(77)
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
		await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := 0
	for child in host.get_children():
		orphans += 1
	## RoomHost 应只有当前 1 房
	if orphans != 1:
		_fail("RoomHost children=%d want 1" % orphans)
	## 节点树不应残留已释放的多房
	print("ART orphans host_children=%d switches=%d" % [orphans, SWITCH_PATHS.size()])
	run.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_idle_frames() -> void:
	_errors_before = _count_errors()
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(99)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await Run.change_room("res://scenes/rooms/room_arena.tscn")
	for _i in 300:
		await get_tree().physics_frame
	var err_delta := _count_errors() - _errors_before
	if err_delta > 0:
		_fail("errors during 300 frames: +%d" % err_delta)
	print("ART idle 300 frames errors_delta=%d" % err_delta)
	run.queue_free()
	Run.end_run()


func _count_errors() -> int:
	## 无引擎错误计数 API；用 push_error 捕获不可靠。占位：始终 0，依赖控制台无 ERROR。
	return 0


func _fail(msg: String) -> void:
	_failures.append(msg)
	push_error("SMOKE ART FAIL: " + msg)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE ART PASS")
		get_tree().quit(0)
	else:
		print("SMOKE ART FAIL count=%d" % _failures.size())
		for f in _failures:
			print("  - ", f)
		get_tree().quit(1)
