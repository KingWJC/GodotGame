extends Node

## 叙事截图：营地三 NPC / 对话 / 纪念品 / 通关·败北结算。非 headless。

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/out/story"))
	Meta.wipe_memory()
	Meta.sigil = 200
	Meta.unlock_keepsake("keep_friend_token")
	Meta.unlock_keepsake("keep_scar_charm")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	_shot("s01_hub_npcs")
	## 对话
	var dlg := hub.get_node_or_null("UI/DialoguePanel") as DialoguePanel
	if dlg != null:
		var Director = preload("res://scripts/story/dialogue_director.gd")
		Director._cache.clear()
		var def = Director.pick("npc_friend", "first_meet")
		if def != null:
			dlg.open_def(def)
			await get_tree().create_timer(0.3).timeout
			_shot("s02_dialogue")
			dlg.visible = false
	## 纪念品
	hub.call("_open_keepsake_panel", false)
	await get_tree().create_timer(0.3).timeout
	_shot("s03_keepsake")
	hub.get_node("UI/KeepsakePanel").visible = false
	## 残信
	hub.call("_open_letter")
	await get_tree().create_timer(0.3).timeout
	_shot("s04_letter")
	if dlg != null:
		dlg.visible = false
	hub.queue_free()
	await get_tree().process_frame
	## 结算
	Run.skip_result_departure = true
	Run.result_victory = true
	Run.region_index = 2
	Run.sigils = 88
	Run.run_stats = {"kills": 12, "rooms_cleared": 9}
	var win := ResultScreen.new()
	add_child(win)
	await get_tree().create_timer(0.35).timeout
	_shot("s05_result_win")
	win.queue_free()
	Run.result_victory = false
	Run.region_index = 1
	var lose := ResultScreen.new()
	add_child(lose)
	await get_tree().create_timer(0.35).timeout
	_shot("s06_result_lose")
	lose.queue_free()
	print("CAPTURE STORY DONE")
	get_tree().quit(0)


func _shot(name: String) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/out/story/%s.png" % name)
	print("SHOT %s" % name)
