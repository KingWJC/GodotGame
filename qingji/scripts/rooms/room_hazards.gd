extends RefCounted

## 战斗/精英/Boss 房布置可破坏物与机关（doc/21 §6.1）。


static func setup(room: Node2D, room_id: String) -> void:
	if room == null:
		return
	_spawn_breakables(room)
	match room_id:
		"room_arena", "room_pillars", "room_corridor", "room_elite":
			_spawn_braziers(room, 2 if room_id != "room_corridor" else 1)
			_spawn_falling_bricks(room, 1)
		"room_boss":
			_spawn_boss_pillars(room)
			_spawn_braziers(room, 2)
		"frost_arena", "frost_pillars", "frost_corridor", "frost_elite":
			_spawn_slip_zones(room, 2 if room_id != "frost_corridor" else 1)
			_spawn_falling_ice(room, 2 if room_id == "frost_elite" else 1)
		"frost_boss":
			_spawn_boss_pillars(room)
			_spawn_falling_ice(room, 3)


static func _spawn_breakables(room: Node2D) -> void:
	if room.get_node_or_null("Breakables") != null:
		return
	var host := Node2D.new()
	host.name = "Breakables"
	room.add_child(host)
	var spots: Array = []
	if room.has_meta("anchor_breakables"):
		spots = room.get_meta("anchor_breakables")
	if spots.is_empty() and room.has_meta("anchor_props"):
		## 无 B 格时：取部分道具锚点作可破坏（占位）。
		var props: Array = room.get_meta("anchor_props")
		for i in mini(props.size(), 3):
			spots.append(props[i])
	var Breakable = load("res://scripts/rooms/breakable.gd")
	for i in spots.size():
		var b = Breakable.new()
		b.name = "Breakable_%d" % i
		b.kind = Breakable.Kind.POT if i % 2 == 0 else Breakable.Kind.CRATE
		b.position = spots[i]
		host.add_child(b)


static func _spawn_braziers(room: Node2D, count: int) -> void:
	if room.get_node_or_null("Hazards") == null:
		var h := Node2D.new()
		h.name = "Hazards"
		room.add_child(h)
	var host := room.get_node("Hazards") as Node2D
	var size := _room_size(room)
	var Brazier = load("res://scripts/rooms/hazard_brazier.gd")
	var positions: Array[Vector2] = [
		Vector2(size.x * 0.28, size.y * 0.35),
		Vector2(size.x * 0.72, size.y * 0.35),
		Vector2(size.x * 0.5, size.y * 0.68),
	]
	for i in mini(count, positions.size()):
		var node = Brazier.new()
		node.name = "Brazier_%d" % i
		node.position = positions[i]
		host.add_child(node)


static func _spawn_falling_bricks(room: Node2D, count: int) -> void:
	if room.get_node_or_null("Hazards") == null:
		var h := Node2D.new()
		h.name = "Hazards"
		room.add_child(h)
	var host := room.get_node("Hazards") as Node2D
	var size := _room_size(room)
	var Brick = load("res://scripts/rooms/hazard_falling_brick.gd")
	for i in count:
		var node = Brick.new()
		node.name = "FallingBrick_%d" % i
		node.position = Vector2(size.x * (0.4 + 0.15 * float(i)), size.y * 0.55)
		host.add_child(node)


static func _spawn_boss_pillars(room: Node2D) -> void:
	## 两侧可破坏柱（doc/21）。
	if room.get_node_or_null("Breakables") == null:
		var host := Node2D.new()
		host.name = "Breakables"
		room.add_child(host)
	var host2 := room.get_node("Breakables") as Node2D
	var size := _room_size(room)
	var Breakable = load("res://scripts/rooms/breakable.gd")
	for i in 2:
		var b = Breakable.new()
		b.name = "BossPillar_%d" % i
		b.kind = Breakable.Kind.PILLAR
		b.max_hp = 60.0
		b.hp = 60.0
		b.position = Vector2(size.x * (0.32 if i == 0 else 0.68), size.y * 0.42)
		host2.add_child(b)


static func _spawn_slip_zones(room: Node2D, count: int) -> void:
	if room.get_node_or_null("Hazards") == null:
		var h := Node2D.new()
		h.name = "Hazards"
		room.add_child(h)
	var host := room.get_node("Hazards") as Node2D
	var size := _room_size(room)
	var Slip = load("res://scripts/rooms/ice_slip_zone.gd")
	for i in count:
		var zone = Slip.new()
		zone.name = "IceSlip_%d" % i
		zone.position = Vector2(size.x * (0.35 + 0.25 * float(i)), size.y * 0.58)
		host.add_child(zone)


static func _spawn_falling_ice(room: Node2D, count: int) -> void:
	if room.get_node_or_null("Hazards") == null:
		var h := Node2D.new()
		h.name = "Hazards"
		room.add_child(h)
	var host := room.get_node("Hazards") as Node2D
	var size := _room_size(room)
	var Ice = load("res://scripts/rooms/hazard_falling_ice.gd")
	for i in count:
		var node = Ice.new()
		node.name = "FallingIce_%d" % i
		node.position = Vector2(size.x * (0.38 + 0.18 * float(i)), size.y * 0.48)
		host.add_child(node)


static func _room_size(room: Node2D) -> Vector2:
	var cam := room.get_node_or_null("Camera2D") as Camera2D
	if cam != null and cam.limit_right > 0:
		return Vector2(float(cam.limit_right), float(cam.limit_bottom))
	return Vector2(1280, 768)
