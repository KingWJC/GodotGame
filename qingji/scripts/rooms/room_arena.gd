extends Node2D

## 通用战斗/精英/小房入口。尺寸与波次由 RoomDef 驱动。

@export var layout: String = "combat"
@export var def_path: String = "res://data/rooms/room_arena.tres"

@onready var ground: TileMapLayer = $Ground
@onready var walls: TileMapLayer = $Walls
@onready var camera: Camera2D = $Camera2D

var room_def: RoomDef
var content_pending: bool = false


func _ready() -> void:
	room_def = load(def_path) as RoomDef
	if room_def == null:
		room_def = RoomDef.new()
		room_def.id = name.to_snake_case()
		room_def.layout = layout
		room_def.width_tiles = 40
		room_def.height_tiles = 24
	var Builder = load("res://scripts/rooms/room_builder.gd")
	Builder.paint(self, room_def)
	var atmosphere := load("res://scripts/rooms/room_atmosphere.gd")
	atmosphere.apply(self, room_def.id if room_def != null else "room_arena")
	var rid := room_def.id if room_def != null else "room_arena"
	if rid in [
		"room_arena", "room_pillars", "room_corridor", "room_elite",
		"frost_arena", "frost_pillars", "frost_corridor", "frost_elite",
	]:
		preload("res://scripts/rooms/room_hazards.gd").setup(self, rid)
	var extra := get_node_or_null("YSortEntities/Player")
	if extra != null and Run.active:
		extra.remove_from_group("player")
		extra.process_mode = Node.PROCESS_MODE_DISABLED
		extra.queue_free()
	_setup_by_layout()


func is_content_pending() -> bool:
	return content_pending


func set_content_pending(value: bool) -> void:
	content_pending = value


func _setup_by_layout() -> void:
	var kind := layout
	if room_def != null and room_def.type != "":
		kind = room_def.type if layout == "combat" and room_def.type != "combat" else layout
	## treasure/shop/event 以 layout / def.type 为准。
	if layout == "treasure" or (room_def != null and room_def.type == "treasure"):
		preload("res://scripts/rooms/room_content.gd").setup(self, "treasure")
		return
	if layout == "shop" or (room_def != null and room_def.type == "shop"):
		preload("res://scripts/rooms/room_content.gd").setup(self, "shop")
		return
	if layout == "event" or layout == "fountain" or (room_def != null and room_def.type == "event"):
		preload("res://scripts/rooms/room_content.gd").setup(self, "event")
		return
	if not Run.active:
		return
	if layout == "elite" or (room_def != null and room_def.type == "elite"):
		var stock := load("res://scripts/rooms/room_stock.gd")
		stock.fill(self, "elite", room_def)
		return
	if room_def != null and room_def.wave_max > 0 and (layout == "combat" or room_def.type == "combat"):
		var waves := preload("res://scripts/rooms/room_waves.gd").new()
		waves.name = "WaveController"
		add_child(waves)
		waves.setup(self, room_def)
