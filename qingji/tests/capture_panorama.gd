extends Node

## 大房间全景截图：战斗大 / Boss / 精英；输出 tests/out/panorama/。


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://tests/out/panorama")
	var shots: Array = [
		{"id": "r1_arena", "scene": "res://scenes/rooms/room_arena.tscn"},
		{"id": "r1_elite", "scene": "res://scenes/rooms/room_elite.tscn"},
		{"id": "r1_boss", "scene": "res://scenes/rooms/room_boss.tscn"},
		{"id": "r2_arena", "scene": "res://scenes/rooms/room_frost_arena.tscn"},
		{"id": "r2_boss", "scene": "res://scenes/rooms/room_frost_boss.tscn"},
	]
	for entry: Dictionary in shots:
		var path := str(entry["scene"])
		if not ResourceLoader.exists(path):
			print("PANORAMA skip missing %s" % path)
			continue
		var room := (load(path) as PackedScene).instantiate() as Node2D
		add_child(room)
		await get_tree().process_frame
		await get_tree().process_frame
		var rect := _room_rect(room)
		var vp := get_viewport()
		var img := vp.get_texture().get_image()
		var out := "res://tests/out/panorama/%s.png" % str(entry["id"])
		img.save_png(out)
		print("PANORAMA %s rect=%.0fx%.0f → %s" % [entry["id"], rect.size.x, rect.size.y, out])
		room.queue_free()
		await get_tree().process_frame
	print("PANORAMA DONE")
	get_tree().quit(0)


func _room_rect(room: Node2D) -> Rect2:
	var walls := room.get_node_or_null("Walls") as TileMapLayer
	if walls != null:
		var used := walls.get_used_rect()
		return Rect2(used.position * 32, used.size * 32)
	return Rect2(0, 0, 1280, 768)
