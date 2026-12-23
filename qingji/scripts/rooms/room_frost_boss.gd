extends "res://scripts/rooms/room_boss.gd"

## 寒霜 Boss 房：48×30 + frost TileSet/氛围/冰面与落冰。

const FROST_DEF := "res://data/rooms/frost_boss.tres"


func _ready() -> void:
	room_def = load(FROST_DEF) as RoomDef
	if room_def == null:
		room_def = RoomDef.new()
		room_def.id = "frost_boss"
		room_def.width_tiles = 48
		room_def.height_tiles = 30
		room_def.camera_mode = "follow"
		room_def.tileset_path = "res://data/tilesets/frost_v2.tres"
		room_def.theme_id = "frost"
	var Builder = load("res://scripts/rooms/room_builder.gd")
	Builder.paint(self, room_def)
	_fit_borders_and_doors(room_def.pixel_size())
	var atmosphere := load("res://scripts/rooms/room_atmosphere.gd")
	atmosphere.apply(self, "frost_boss")
	preload("res://scripts/rooms/room_hazards.gd").setup(self, "frost_boss")
	_ensure_phase2_ring()
	_spawn_slip_lanes()


func _spawn_slip_lanes() -> void:
	if get_node_or_null("SlipZones") != null:
		return
	var host := Node2D.new()
	host.name = "SlipZones"
	add_child(host)
	var size := room_def.pixel_size() if room_def != null else Vector2i(1536, 960)
	for i in 3:
		var zone = (load("res://scripts/rooms/ice_slip_zone.gd") as GDScript).new()
		zone.name = "Slip_%d" % i
		zone.position = Vector2(float(size.x) * (0.28 + 0.22 * float(i)), float(size.y) * 0.62)
		host.add_child(zone)


func _physics_process(_delta: float) -> void:
	var boss := get_node_or_null("Boss") as EnemyController
	if boss == null or not is_instance_valid(boss) or boss.hp <= 0.0:
		open_exit()
