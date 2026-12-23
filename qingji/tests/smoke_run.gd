extends Node

const ROOM_PATHS: Array[String] = [
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_pillars.tscn",
	"res://scenes/rooms/room_corridor.tscn",
	"res://scenes/rooms/room_elite.tscn",
	"res://scenes/rooms/room_treasure.tscn",
	"res://scenes/rooms/room_shop.tscn",
	"res://scenes/rooms/room_fountain.tscn",
	"res://scenes/rooms/room_boss.tscn",
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_corridor.tscn",
]

var _failures: PackedStringArray = PackedStringArray()
var _Builder = preload("res://scripts/run/region_graph_builder.gd")


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_no_global_rand()
	_assert_same_seed()
	_assert_different_seed()
	for sample: int in range(1, 41):
		Run.start_run(sample)
		_assert_structure(sample)
	await _assert_room_switches()
	_finish()


func _assert_same_seed() -> void:
	Run.start_run(42)
	var first := Run.map_canonical()
	var hash_value := Run.map_hash()
	Run.start_run(42)
	var second := Run.map_canonical()
	print("MAP_HASH 42 %d" % hash_value)
	if first != second or hash_value != Run.map_hash():
		_fail("same seed produced different maps")


func _assert_different_seed() -> void:
	Run.start_run(42)
	var base := Run.map_canonical()
	var differed := false
	for sample: int in range(1, 41):
		if sample == 42:
			continue
		Run.start_run(sample)
		if Run.map_canonical() != base:
			differed = true
			break
	if not differed:
		_fail("different seeds never changed a floor")


func _assert_structure(sample: int) -> void:
	## H4：区域图结构（替代 7 层二选一）。
	var g: Dictionary = Run.region_graph
	if g.is_empty():
		_fail("seed %d empty region_graph" % sample)
		return
	var errors: PackedStringArray = _Builder.validate(g)
	for e in errors:
		_fail("seed %d %s" % [sample, e])
	var nodes: Dictionary = g.get("nodes", {})
	if nodes.size() != 10:
		_fail("seed %d node_count %d want 10" % [sample, nodes.size()])
	var entrance := str(g.get("entrance_id", ""))
	var boss := str(g.get("boss_id", ""))
	if _Builder.node_type(g, entrance) != "combat":
		_fail("seed %d entrance not combat" % sample)
	if _Builder.node_type(g, boss) != "boss":
		_fail("seed %d boss node wrong" % sample)
	if not (_Builder.outs_of(g, boss) as Array).is_empty():
		_fail("seed %d boss has outbound" % sample)
	var elite_n := 0
	var shop_n := 0
	for id in nodes.keys():
		var t := str((nodes[id] as Dictionary).get("type", ""))
		if t == "elite":
			elite_n += 1
		if t == "shop":
			shop_n += 1
	if elite_n < 1 or elite_n > 2:
		_fail("seed %d elite %d" % [sample, elite_n])
	if shop_n < 1:
		_fail("seed %d no shop" % sample)


func _assert_room_switches() -> void:
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().physics_frame
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for index in ROOM_PATHS.size():
		await Run.change_room(ROOM_PATHS[index])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var after := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var orphans := int(after - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("room switches left %d orphan nodes" % orphans)
	var host := run.get_node("RoomHost")
	if host.get_child_count() != 1:
		_fail("RoomHost should hold one room, has %d" % host.get_child_count())


func _assert_no_global_rand() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/run/run_manager.gd")
	if source.contains("randi()") or source.contains("randf()") or source.contains("change_scene"):
		_fail("run manager uses global rand or change_scene")


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE RUN PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
