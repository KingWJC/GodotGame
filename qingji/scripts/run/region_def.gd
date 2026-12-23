class_name RegionDef
extends Resource

## 区域配置（占位可调）。配额合计应等于 node_count。

@export var id: String = "biome_1"
@export var display_name: String = "青棘残垣"
@export var node_count: int = 10
@export var combat: int = 5
@export var elite: int = 1
@export var treasure: int = 1
@export var shop: int = 1
@export var event: int = 1
@export var fountain: int = 0
@export var boss: int = 1
@export var combat_scenes: PackedStringArray = PackedStringArray([
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_pillars.tscn",
	"res://scenes/rooms/room_corridor.tscn",
])
@export var elite_scene: String = "res://scenes/rooms/room_elite.tscn"
@export var treasure_scene: String = "res://scenes/rooms/room_treasure.tscn"
@export var shop_scene: String = "res://scenes/rooms/room_shop.tscn"
@export var event_scene: String = "res://scenes/rooms/room_fountain.tscn"
@export var fountain_scene: String = "res://scenes/rooms/room_fountain.tscn"
@export var boss_scene: String = "res://scenes/rooms/room_boss.tscn"


func scene_for(type_name: String, rng: RandomNumberGenerator) -> String:
	match type_name:
		"combat":
			if combat_scenes.is_empty():
				return "res://scenes/rooms/room_arena.tscn"
			return combat_scenes[rng.randi_range(0, combat_scenes.size() - 1)]
		"elite":
			return elite_scene
		"treasure":
			return treasure_scene
		"shop":
			return shop_scene
		"event":
			return event_scene
		"fountain":
			return fountain_scene
		"boss":
			return boss_scene
		_:
			return "res://scenes/rooms/room_arena.tscn"
