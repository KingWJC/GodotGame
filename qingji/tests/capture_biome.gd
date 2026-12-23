extends Node

## H4 截图：区域图入口、选门、Boss（c13_*）。

const OUT_DIR := "res://tests/out"

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().create_timer(0.35).timeout
	await _capture("c13_biome1_entrance")

	## 清房后开选门
	Run.call("_mark_cleared")
	Run.call("_set_door", true)
	await get_tree().physics_frame
	Run.request_next_floor()
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	await _capture("c13_door_picker")
	if Run.route_open:
		var picker := get_tree().get_first_node_in_group("route_picker") as RoutePicker
		if picker == null:
			picker = get_tree().root.find_child("RoutePicker", true, false) as RoutePicker
		if picker != null:
			picker.pick(0)
	get_tree().paused = false
	await Run.wait_until_idle()
	await get_tree().create_timer(0.35).timeout
	await _capture("c13_next_room")

	## Boss 房
	await Run.enter_room(str(Run.region_graph.get("boss_id", "n9")))
	await Run.wait_until_idle()
	await get_tree().create_timer(0.45).timeout
	await _capture("c13_biome1_boss")

	run.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE BIOME PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE BIOME FAIL")
		get_tree().quit(1)


func _capture(stem: String) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_failures.append(stem)
		return
	var err := img.save_png("%s/%s.png" % [OUT_DIR, stem])
	print("SHOT %s err=%d" % [stem, err])
	if err != OK:
		_failures.append(stem)
