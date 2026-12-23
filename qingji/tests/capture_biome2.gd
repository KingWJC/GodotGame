extends Node

## H6 截图：c15_*.png → tests/out/

const OUT_DIR := "res://tests/out"


func _ready() -> void:
	await _run()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await _capture("c15_biome1_mid")
	Run.advance_to_region(2)
	await Run.wait_until_idle()
	await get_tree().physics_frame
	await _capture("c15_biome2_entrance")
	await _force_clear()
	var opts := Run.current_door_options()
	if not opts.is_empty():
		await Run.enter_door(0)
		await Run.wait_until_idle()
	await _capture("c15_biome2_combat")
	var boss_id := str(Run.region_graph.get("boss_id", ""))
	if not boss_id.is_empty():
		await Run.enter_room(boss_id)
		await Run.wait_until_idle()
	await _capture("c15_biome2_boss")
	var host := run.get_node("RoomHost")
	if host.get_child_count() > 0:
		var room: Node = host.get_child(0)
		var boss := room.get_node_or_null("Boss") as BossController
		if boss != null and boss.definition != null:
			boss.receive_hit(boss.definition.max_hp * 0.55, 0.0, Vector2.RIGHT)
			await get_tree().physics_frame
			await get_tree().physics_frame
	await _capture("c15_biome2_boss_phase2")
	print("CAPTURE BIOME2 DONE")
	run.queue_free()
	Run.end_run()
	get_tree().quit(0)


func _force_clear() -> void:
	if not bool(Run.get("_cleared")):
		Run.call("_mark_cleared")
		await get_tree().physics_frame


func _capture(stem: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("%s/%s.png" % [OUT_DIR, stem])
	print("SHOT %s err=%d" % [stem, err])
