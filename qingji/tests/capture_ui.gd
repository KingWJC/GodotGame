extends Node

const OUT_DIR := "res://tests/out"
var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	## 标题
	var boot := (load("res://scenes/boot/boot.tscn") as PackedScene).instantiate()
	add_child(boot)
	await get_tree().create_timer(0.35).timeout
	await _capture("c9_title")
	boot.queue_free()
	await get_tree().process_frame
	## 营地 + 商店
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await get_tree().create_timer(0.3).timeout
	await _capture("c9_hub")
	hub._open_shop("relic")
	await get_tree().create_timer(0.3).timeout
	await _capture("c9_shop")
	hub.queue_free()
	await get_tree().process_frame
	## 局内 HUD / 暂停 / 路线
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().create_timer(0.35).timeout
	await _capture("c9_hud")
	var pause := run.get_node("PauseMenu") as PauseMenu
	pause.open_menu()
	await get_tree().create_timer(0.25).timeout
	await _capture("c9_pause")
	pause._open_settings()
	await get_tree().create_timer(0.25).timeout
	await _capture("c9_settings")
	pause.close_menu()
	get_tree().paused = false
	## 三选一
	Run.offer_standard_reward()
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await _capture("c9_reward")
	if Run.reward_open:
		Run.choose_reward(0)
	get_tree().paused = false
	## 路线
	Run.request_next_floor()
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	await _capture("c9_route")
	if Run.route_open:
		var picker := get_tree().get_first_node_in_group("route_picker") as RoutePicker
		if picker != null:
			picker.pick(0)
	get_tree().paused = false
	await Run.wait_until_idle()
	run.queue_free()
	Run.end_run()
	if _failures.is_empty():
		print("CAPTURE UI PASS")
		get_tree().quit(0)
	else:
		print("CAPTURE UI FAIL")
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
