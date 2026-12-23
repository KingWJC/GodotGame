extends RefCounted

## 宝箱/商店/事件内容装配。数值来自 levels.tres。


static func config() -> LevelsConfig:
	var loaded := load("res://data/config/levels.tres")
	if loaded is LevelsConfig:
		return loaded as LevelsConfig
	return LevelsConfig.new()


static func content_rng(tag: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var base := 0
	if Run.active:
		base = int(Run.seed) + Run.floor * 1000
	rng.seed = base + hash(tag) + 9001
	return rng


static func setup(room: Node2D, layout: String) -> void:
	match layout:
		"treasure":
			_setup_treasure(room)
		"shop":
			_setup_shop(room)
		"event", "fountain":
			_setup_event(room)


static func _setup_treasure(room: Node2D) -> void:
	if room.get_node_or_null("TreasureChest") != null:
		return
	var chest := preload("res://scripts/rooms/treasure_chest.gd").new()
	chest.name = "TreasureChest"
	var spawn := room.get_node_or_null("PlayerSpawn") as Node2D
	var size := _room_px(room)
	chest.position = Vector2(size.x * 0.55, size.y * 0.48)
	if spawn != null:
		chest.position = spawn.position + Vector2(80, 0)
	room.add_child(chest)
	if room.has_method("set_content_pending"):
		room.call("set_content_pending", true)


static func _setup_shop(room: Node2D) -> void:
	if room.get_node_or_null("ShopStall") != null:
		return
	var stall := preload("res://scripts/rooms/shop_stall.gd").new()
	stall.name = "ShopStall"
	var size := _room_px(room)
	stall.position = Vector2(size.x * 0.5, size.y * 0.42)
	room.add_child(stall)
	if room.has_method("set_content_pending"):
		room.call("set_content_pending", true)
	## 商店内容已展示：可离开（仍可继续购买）。
	if Run.active and Run.has_method("complete_content_room"):
		Run.call_deferred("complete_content_room")


static func _setup_event(room: Node2D) -> void:
	if room.get_node_or_null("EventPanel") != null:
		return
	var panel := preload("res://scripts/rooms/event_panel.gd").new()
	panel.name = "EventPanel"
	room.add_child(panel)
	if room.has_method("set_content_pending"):
		room.call("set_content_pending", true)


static func _room_px(room: Node2D) -> Vector2:
	var cam := room.get_node_or_null("Camera2D") as Camera2D
	if cam != null and cam.limit_right > 0:
		return Vector2(float(cam.limit_right), float(cam.limit_bottom))
	return Vector2(768, 448)
