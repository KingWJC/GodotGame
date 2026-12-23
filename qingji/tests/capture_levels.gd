extends Node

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
	if Run.reward_open:
		Run.choose_reward(0)
	get_tree().paused = false

	await Run.change_room("res://scenes/rooms/room_treasure.tscn")
	await get_tree().create_timer(0.4).timeout
	await _capture("c7_treasure")

	await Run.change_room("res://scenes/rooms/room_shop.tscn")
	await get_tree().create_timer(0.4).timeout
	await _capture("c7_shop")

	await Run.change_room("res://scenes/rooms/room_fountain.tscn")
	await get_tree().create_timer(0.4).timeout
	await _capture("c7_event")
	var host := run.get_node("RoomHost")
	var panel := host.get_child(0).get_node_or_null("EventPanel")
	if panel != null and panel.has_method("choose"):
		panel.call("choose", 0)
	await get_tree().physics_frame
	get_tree().paused = false
	Run.request_next_floor()
	await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	await _capture("c7_route")
	if Run.route_open:
		var picker := _find_picker()
		if picker != null:
			picker.pick(0)
	get_tree().paused = false

	run.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE LEVELS PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE LEVELS FAIL")
		get_tree().quit(1)


func _find_picker() -> RoutePicker:
	var grouped := get_tree().get_first_node_in_group("route_picker") as RoutePicker
	if grouped != null:
		return grouped
	return get_tree().root.find_child("RoutePicker", true, false) as RoutePicker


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
