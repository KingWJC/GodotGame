extends Node2D

const DEF_PATH := "res://data/rooms/room_boss.tres"

var exit_open: bool = false
var room_def: RoomDef


func _ready() -> void:
	room_def = load(DEF_PATH) as RoomDef
	if room_def == null:
		room_def = RoomDef.new()
		room_def.id = "room_boss"
		room_def.width_tiles = 48
		room_def.height_tiles = 30
		room_def.camera_mode = "follow"
	var Builder = load("res://scripts/rooms/room_builder.gd")
	Builder.paint(self, room_def)
	_fit_borders_and_doors(room_def.pixel_size())
	var atmosphere := load("res://scripts/rooms/room_atmosphere.gd")
	atmosphere.apply(self, room_def.id if room_def != null else "room_boss")
	preload("res://scripts/rooms/room_hazards.gd").setup(self, "room_boss")
	_ensure_phase2_ring()


func _ensure_phase2_ring() -> void:
	## 二阶段中央冰环标记（视觉占位；Boss 切阶段时激活）。
	if get_node_or_null("Phase2RingMark") != null:
		return
	var mark := Node2D.new()
	mark.name = "Phase2RingMark"
	var size := room_def.pixel_size() if room_def != null else Vector2i(1536, 960)
	mark.position = Vector2(size.x * 0.55, size.y * 0.5)
	add_child(mark)


func _fit_borders_and_doors(size: Vector2i) -> void:
	## H3：按 48×30（或 Def）重设 BorderWalls / EntranceLock / ExitDoor，避免旧 34×22 硬编码。
	var w := float(size.x)
	var h := float(size.y)
	var cx := w * 0.5
	var cy := h * 0.5
	_set_static_rect("BorderWalls/WallTop", Vector2(cx, 16), Vector2(w, 32))
	_set_static_rect("BorderWalls/WallBottom", Vector2(cx, h - 16), Vector2(w, 32))
	_set_static_rect("BorderWalls/WallLeft", Vector2(16, cy), Vector2(32, h))
	_set_static_rect("BorderWalls/WallRight", Vector2(w - 16, cy), Vector2(32, h))
	## 左入口锁、右出口（视觉占位；通关仍开 ExitDoor）
	_set_static_rect("EntranceLock", Vector2(48, cy), Vector2(32, mini(h * 0.45, 320.0)))
	_set_static_rect("ExitDoor", Vector2(w - 48, cy), Vector2(32, mini(h * 0.45, 320.0)))
	var spawn := get_node_or_null("PlayerSpawn") as Node2D
	if spawn != null and not has_meta("layout_variant"):
		spawn.position = Vector2(w * 0.22, cy)
	var boss := get_node_or_null("Boss") as Node2D
	if boss != null:
		boss.position = Vector2(w * 0.55, cy)


func _set_static_rect(path: String, pos: Vector2, rect_size: Vector2) -> void:
	var body := get_node_or_null(path) as StaticBody2D
	if body == null:
		return
	body.position = pos
	var shape_node := body.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = rect_size
	shape_node.shape = rect
	var spr := body.get_node_or_null("Sprite2D") as Sprite2D
	if spr != null:
		spr.scale = Vector2(1.0, maxf(rect_size.y / 32.0, 1.0))


func _physics_process(_delta: float) -> void:
	var boss := get_node_or_null("Boss") as BossController
	if boss == null or not is_instance_valid(boss) or boss.hp <= 0.0:
		open_exit()


func open_exit() -> void:
	if exit_open:
		return
	exit_open = true
	var shape := get_node_or_null("ExitDoor/CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
	var marker := get_node_or_null("ExitDoor/Sprite2D") as CanvasItem
	if marker != null:
		marker.modulate = Color(0.4, 0.85, 0.45, 0.45)
