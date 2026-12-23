extends Node

## H9：BGM 键表、SFX 预载、无头静音、总线存在。


func _ready() -> void:
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	var mgr := get_tree().root.get_node_or_null("Game/AudioManager")
	if mgr == null:
		print("SMOKE AUDIO FAIL no AudioManager")
		get_tree().quit(1)
		return
	if AudioServer.get_bus_index("Music") < 0 or AudioServer.get_bus_index("SFX") < 0:
		print("SMOKE AUDIO FAIL missing Music/SFX bus")
		get_tree().quit(1)
		return
	var keys: Array = [
		"hub", "r1_combat", "r1_elite", "r1_boss", "r1_shop",
		"r2_combat", "r2_elite", "r2_boss", "r2_shop", "fallback",
	]
	for key: String in keys:
		var path := str(AudioCue.BGM.get(key, ""))
		if path == "" or not ResourceLoader.exists(path):
			print("SMOKE AUDIO FAIL bgm missing %s → %s" % [key, path])
			get_tree().quit(1)
			return
		AudioCue.cue_bgm_key(key)
	var sfx_ids: Array = [
		"hit", "slash", "dash", "death", "pickup",
		"ui_accept", "ui_cancel", "ui_hover", "warn", "boon", "boss_hit", "enemy_hit",
	]
	for id: String in sfx_ids:
		if not AudioCue.SFX.has(id):
			print("SMOKE AUDIO FAIL sfx id %s" % id)
			get_tree().quit(1)
			return
		if not ResourceLoader.exists(str(AudioCue.SFX[id])):
			print("SMOKE AUDIO FAIL sfx file %s" % id)
			get_tree().quit(1)
			return
		AudioCue.cue(id)
	## 无头不得真正开播（play_sfx/play_bgm 早退）。
	if DisplayServer.get_name() == "headless":
		if mgr._bgm != null and mgr._bgm.playing:
			print("SMOKE AUDIO FAIL headless bgm playing")
			get_tree().quit(1)
			return
	print("SMOKE AUDIO PASS")
	get_tree().quit(0)
