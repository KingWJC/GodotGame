extends Node2D

## FeelFx 场景宿主：跑闪白/残影协程；切房随 RoomHost 释放。


func _run_feel_flash(sprite: CanvasItem, frames: int) -> void:
	if not is_instance_valid(sprite):
		return
	var left := frames
	while left > 0 and is_inside_tree():
		await get_tree().physics_frame
		if not is_instance_valid(sprite):
			return
		left -= 1
		var mat := sprite.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("flash", float(left) / float(maxi(1, frames)))
	if is_instance_valid(sprite):
		var mat2 := sprite.material as ShaderMaterial
		if mat2 != null:
			mat2.set_shader_parameter("flash", 0.0)


func _run_feel_ghost(ghost: CanvasItem, frames: int) -> void:
	if not is_instance_valid(ghost):
		return
	var left := frames
	var start_a := ghost.modulate.a
	while left > 0 and is_inside_tree():
		await get_tree().physics_frame
		if not is_instance_valid(ghost):
			return
		left -= 1
		var c := ghost.modulate
		c.a = start_a * float(left) / float(maxi(1, frames))
		ghost.modulate = c
	if is_instance_valid(ghost):
		HitFeel.recycle_ghost(ghost as Node2D)
