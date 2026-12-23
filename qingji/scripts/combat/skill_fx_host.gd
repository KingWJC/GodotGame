extends Node2D

## SkillFxLayer 宿主：跑跟随光环协程。


func run_follow(wrap: Node2D, body: Node2D, life_frames: int) -> void:
	var left := life_frames
	while left > 0 and is_instance_valid(wrap) and is_instance_valid(body) and is_inside_tree():
		wrap.global_position = body.global_position
		await get_tree().physics_frame
		left -= 1
	if is_instance_valid(wrap):
		wrap.visible = false
		wrap.queue_free()
	(load("res://scripts/combat/skill_fx.gd") as GDScript).note_follow_freed(wrap)
