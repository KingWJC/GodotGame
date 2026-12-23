extends Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out"))
	Run.end_run()
	Run.start_run(21)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	for rid: String in ["relic_leech", "relic_ember", "relic_eye", "relic_echo"]:
		Run.add_relic(rid)
	await get_tree().physics_frame
	await _shot("c5_hud_relics")
	Run.offer_reward([
		{"kind": "relic", "relic_id": "relic_ember", "title": "余烬", "rarity": "common"},
		{"kind": "relic", "relic_id": "relic_eye", "title": "猎手之眼", "rarity": "rare"},
		{"kind": "relic", "relic_id": "relic_echo", "title": "回响", "rarity": "epic"},
	])
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _shot("c5_reward_cards")
	Run.choose_reward(0)
	print("CAPTURE TRAITS PASS")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/%s.png" % name)
	print("SHOT res://tests/out/%s.png" % name)
