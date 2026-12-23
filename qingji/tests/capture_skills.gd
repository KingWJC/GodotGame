extends Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	Run.end_run()
	Run.start_run(7)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	var player := Run.bound_player()
	if player == null:
		print("CAPTURE SKILLS FAIL no player")
		get_tree().quit(1)
		return
	player.facing = Vector2.RIGHT
	var shots: Array = [
		["sk_thrust", "c4_thrust"],
		["sk_whirl", "c4_whirl"],
		["sk_guard", "c4_guard"],
		["sk_shot", "c4_shot"],
		["sk_roar", "c4_roar"],
		["sk_blink", "c4_blink"],
	]
	for pair in shots:
		Run.grant_skill(str(pair[0]), 0)
		Run.skill_cd_frames[0] = 0
		Run.try_cast(0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await _shot(str(pair[1]))
	Run.resolve = 100
	Run.try_limit_break()
	await get_tree().physics_frame
	await _shot("c4_limit")
	print("CAPTURE SKILLS PASS")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % name)
	print("SHOT res://tests/out/%s.png" % name)
