extends Node

## 非 headless：重击蓄力 / 击退截图。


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
		player.position = Vector2(240, 180)
		add_child(player)
	player.facing = Vector2.RIGHT
	player.crit_mode = 0
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.global_position + Vector2(36, 0)
	add_child(dummy)
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = (load("res://data/enemies/bandit.tres") as Resource).duplicate(true) as EnemyDef
	enemy.ai_enabled = false
	enemy.hp = 5000.0
	enemy.position = player.global_position + Vector2(40, 36)
	add_child(enemy)
	await get_tree().physics_frame

	Input.action_press("heavy_attack")
	for _i in 20:
		await get_tree().physics_frame
	await _shot("c3_charge")
	var hold := maxi(1, roundi(HitFeel.config().heavy_charge_seconds * 60.0)) + 2
	for _i in hold:
		await get_tree().physics_frame
	Input.action_release("heavy_attack")
	for _i in 22:
		await get_tree().physics_frame
	await _shot("c3_heavy_hit")
	enemy.receive_hit(20.0, 120.0, Vector2.RIGHT)
	for _i in 8:
		await get_tree().physics_frame
	await _shot("c3_knockback")
	print("CAPTURE HEAVY PASS")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % name)
	print("SHOT res://tests/out/%s.png" % name)
