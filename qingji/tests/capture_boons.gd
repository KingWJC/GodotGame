extends Node

## H7 截图 c16_*.png

const OUT_DIR := "res://tests/out"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	get_tree().paused = false
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	Run.add_boon("thorn_combo", "rare")
	Run.add_boon("thorn_roll", "common")
	Run.add_boon("frost_heavy", "epic")
	await _capture("c16_hud_boons")
	Run.offer_reward([
		{"kind": "stat", "stat": "might", "amount": 2, "title": "劲力 +2"},
		{
			"kind": "boon", "boon_id": "wild_crit", "title": "荒野暴击", "rarity": "rare",
			"slot": "light", "patron_id": "patron_wild", "patron_name": "荒野",
			"short_effect": "暴击+", "level_hint": "替换 荆棘连刺",
		},
		{"kind": "relic", "relic_id": "relic_eye", "title": "猎手之眼", "rarity": "rare"},
	])
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture("c16_reward_boon")
	if Run.reward_open:
		Run.choose_reward(1)
	get_tree().paused = false
	await get_tree().process_frame
	## 暂停 Build（ALWAYS 截图）
	var pause := run.get_node_or_null("PauseMenu")
	if pause != null and pause.has_method("open_menu"):
		pause.call("open_menu")
		await get_tree().process_frame
		await _capture("c16_pause_build")
		if pause.has_method("close_menu"):
			pause.call("close_menu")
	get_tree().paused = false
	## frost 路线 HUD
	Run.add_boon("frost_hit", "rare")
	Run.add_boon("frost_elite", "epic")
	await _capture("c16_frost_route")
	print("CAPTURE BOONS DONE")
	run.queue_free()
	Run.end_run()
	get_tree().quit(0)


func _capture(stem: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("%s/%s.png" % [OUT_DIR, stem])
	print("SHOT %s err=%d" % [stem, err])
