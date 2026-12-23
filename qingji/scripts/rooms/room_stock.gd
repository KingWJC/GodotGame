extends RefCounted

## 精英房放入 1 精英 + 2 杂兵。战斗房波次走 room_waves，不走这里。

const SPOTS: Array[Vector2] = [
	Vector2(460, 80),
	Vector2(250, 300),
	Vector2(580, 260),
]


static func fill(room: Node2D, layout: String, def: RoomDef = null) -> void:
	if not Run.active:
		return
	var pace := load("res://data/config/pace.tres")
	var ids: PackedStringArray = pace.elite_ids if layout == "elite" else pace.combat_ids
	if Run.active and int(Run.region_index) >= 2:
		if layout == "elite" and pace.frost_elite_ids.size() > 0:
			ids = pace.frost_elite_ids
		elif pace.frost_combat_ids.size() > 0:
			ids = pace.frost_combat_ids
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var Builder = load("res://scripts/rooms/room_builder.gd")
	var spots: Array[Vector2] = Builder.spawn_spots(def, ids.size()) if def != null else []
	if spots.is_empty():
		spots = SPOTS.duplicate()
	for index in ids.size():
		var enemy_id := str(ids[index])
		var source := load("res://data/enemies/%s.tres" % enemy_id) as EnemyDef
		if source == null or packed == null:
			continue
		var hp_scale := float(pace.trash_hp_scale)
		var elite_mark := str(pace.elite_id)
		if Run.active and int(Run.region_index) >= 2:
			elite_mark = str(pace.frost_elite_id)
		if enemy_id == elite_mark or enemy_id in ["bramble_captain", "lancer", "ice_lance_knight"]:
			hp_scale = float(pace.elite_hp_scale)
		var definition := source.duplicate(true) as EnemyDef
		definition.max_hp = source.max_hp * hp_scale
		if (source.behavior == "captain" or source.behavior == "lancer") and pace != null:
			definition.knockback_resist = maxf(definition.knockback_resist, float(pace.elite_knockback_resist))
		var enemy := packed.instantiate() as EnemyController
		enemy.definition = definition
		enemy.position = spots[index % spots.size()]
		room.add_child(enemy)
