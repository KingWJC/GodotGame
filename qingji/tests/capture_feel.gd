extends Node

## 非 headless：打木桩出 c2 截图。


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	var room := (load("res://scenes/rooms/room_arena.tscn") as PackedScene).instantiate()
	add_child(room)
	await get_tree().physics_frame
	var player := room.get_node_or_null("YSortEntities/Player") as PlayerController
	if player == null:
		player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
		player.position = Vector2(260, 180)
		add_child(player)
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.global_position + Vector2(30, 0)
	add_child(dummy)
	await get_tree().physics_frame
	await _shot("c2_idle")
	for _i in 3:
		dummy.receive_hit(24.0, 20.0, Vector2.RIGHT)
		Hitstop.request(0.06)
		await get_tree().physics_frame
	await _shot("c2_hit")
	player.arm_dash(Vector2.RIGHT)
	player.get_node("StateMachine").transition(&"Dash", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _shot("c2_dash")
	print("CAPTURE FEEL PASS")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % name)
	print("SHOT res://tests/out/%s.png" % name)
