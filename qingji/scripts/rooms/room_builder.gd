extends RefCounted

## H2：按 ASCII 预制块 + TileSet v2 铺房。节点名 Ground/Walls/PlayerSpawn/Camera2D 不变。
## 令牌：# 墙 . 地面 , 细节 P 柱 S 出生 E 敌人 X 门 D 道具 L 光源 F 前景 B 可破坏

const TILE_PX := 32
const TILESET_PATH := "res://data/tilesets/thorn_v2.tres"
const FROST_TILESET_PATH := "res://data/tilesets/frost_v2.tres"
const LayoutScript = preload("res://scripts/rooms/room_layout.gd")

const FLOOR_BASE := Vector2i(0, 0)
const FLOOR_VARIANTS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0),
	Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0),
]
const WALL_TOP := Vector2i(0, 1)
const WALL_FACE := Vector2i(1, 1)
const CORNER_TL := Vector2i(2, 1)
const CORNER_TR := Vector2i(3, 1)
const CORNER_BL := Vector2i(4, 1)
const CORNER_BR := Vector2i(5, 1)
const EDGE_H := Vector2i(6, 1)
const EDGE_V := Vector2i(7, 1)
const DOOR_TILE := Vector2i(0, 2)
const PILLAR_TILE := Vector2i(1, 2)


static func paint(room: Node2D, def: RoomDef) -> void:
	if room == null or def == null:
		return
	var ground := _ensure_layer(room, "Ground", false, 0)
	var walls := _ensure_layer(room, "Walls", true, 1)
	var ts_path := TILESET_PATH
	if def.tileset_path != "":
		ts_path = def.tileset_path
	elif str(def.id).begins_with("frost_") or (Run.active and int(Run.region_index) >= 2):
		ts_path = FROST_TILESET_PATH
	var tileset := load(ts_path) as TileSet
	if tileset == null:
		tileset = load(TILESET_PATH) as TileSet
	if tileset == null:
		tileset = _graybox_tileset()
	ground.tile_set = tileset
	walls.tile_set = tileset
	var frost := ts_path.contains("frost")
	ground.modulate = Color(0.92, 0.96, 1.08, 1.0) if frost else Color(1.04, 1.01, 0.96, 1.0)
	walls.modulate = Color(0.82, 0.9, 1.12, 1.0) if frost else Color(0.94, 0.96, 1.04, 1.0)
	ground.clear()
	walls.clear()
	_clear_pillar_fx(room)

	var seed_value := _layout_seed(def)
	var variant: String = LayoutScript.pick_variant(def.id, seed_value)
	var layout = null
	if variant != "":
		layout = LayoutScript.load_layout(def.id, variant)
	if layout == null or layout.width != def.width_tiles or layout.height != def.height_tiles:
		layout = _fallback_layout(def)
		variant = "fallback"
	if not layout.connectivity_ok():
		push_warning("layout connectivity fail %s/%s — using fallback" % [def.id, variant])
		layout = _fallback_layout(def)
		variant = "fallback"

	_paint_layout(ground, walls, layout, seed_value)
	_place_spawn(room, layout, def)
	_configure_camera(room, def)
	_store_meta(room, layout, variant, seed_value)
	_place_door_markers(room, layout)
	_place_path_lights(room, layout)


static func spawn_spots(def: RoomDef, count: int) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	if def == null or count <= 0:
		return spots
	## 优先用当前局已粉刷的 layout 敌人站位（同 seed 一致）。
	var seed_value := _layout_seed(def)
	var variant: String = LayoutScript.pick_variant(def.id, seed_value)
	var layout = null
	if variant != "":
		layout = LayoutScript.load_layout(def.id, variant)
	if layout != null and not layout.enemy_cells.is_empty():
		for i in count:
			var cell: Vector2i = layout.enemy_cells[i % layout.enemy_cells.size()]
			spots.append(layout.cell_center(cell, TILE_PX))
		return spots
	## 回退：旧比例点
	var w := float(def.width_tiles * TILE_PX)
	var h := float(def.height_tiles * TILE_PX)
	var candidates: Array[Vector2] = [
		Vector2(w * 0.72, h * 0.28),
		Vector2(w * 0.40, h * 0.72),
		Vector2(w * 0.82, h * 0.62),
		Vector2(w * 0.55, h * 0.40),
		Vector2(w * 0.30, h * 0.50),
		Vector2(w * 0.65, h * 0.75),
	]
	for i in count:
		spots.append(candidates[i % candidates.size()])
	return spots


static func layout_variant_for(def: RoomDef) -> String:
	if def == null:
		return ""
	return LayoutScript.pick_variant(def.id, _layout_seed(def))


static func _layout_seed(def: RoomDef) -> int:
	var seed_value := hash(def.id)
	if Run.active:
		seed_value = int(Run.seed) + Run.floor * 17 + hash(def.id)
	return seed_value


static func _paint_layout(ground: TileMapLayer, walls: TileMapLayer, layout, seed_value: int) -> void:
	var width: int = layout.width
	var height: int = layout.height
	for y in height:
		for x in width:
			var ch: String = layout.at(x, y)
			var cell := Vector2i(x, y)
			if ch == "#" or ch == "P":
				var atlas: Vector2i = _wall_atlas(layout, x, y, ch)
				walls.set_cell(cell, 0, atlas)
				## 墙下也铺基础地，避免透视露空
				ground.set_cell(cell, 0, FLOOR_BASE)
			else:
				var floor_atlas: Vector2i = FLOOR_BASE
				if ch == ",":
					floor_atlas = _detail_floor(x, y, seed_value)
				else:
					## 低频噪声成片：密度约 ≤15%，禁止棋盘
					floor_atlas = _noise_floor(x, y, seed_value)
				ground.set_cell(cell, 0, floor_atlas)
				if ch == "X":
					## 门格可行走；door 图块无碰撞。
					walls.set_cell(cell, 0, DOOR_TILE)


static func _wall_atlas(layout, x: int, y: int, ch: String) -> Vector2i:
	if ch == "P":
		return PILLAR_TILE
	var wall_n: bool = layout.is_wall(x, y - 1)
	var wall_s: bool = layout.is_wall(x, y + 1)
	var wall_e: bool = layout.is_wall(x + 1, y)
	var wall_w: bool = layout.is_wall(x - 1, y)
	var walk_s: bool = layout.is_walkable(x, y + 1)
	var walk_n: bool = layout.is_walkable(x, y - 1)
	var walk_e: bool = layout.is_walkable(x + 1, y)
	var walk_w: bool = layout.is_walkable(x - 1, y)
	## 外角
	if (not wall_w or walk_w) and (not wall_n or walk_n) and wall_s and wall_e:
		return CORNER_TL
	if (not wall_e or walk_e) and (not wall_n or walk_n) and wall_s and wall_w:
		return CORNER_TR
	if (not wall_w or walk_w) and (not wall_s or walk_s) and wall_n and wall_e:
		return CORNER_BL
	if (not wall_e or walk_e) and (not wall_s or walk_s) and wall_n and wall_w:
		return CORNER_BR
	## 朝向可行走的一侧用墙面（碰撞带）；背侧用墙顶
	if walk_s:
		return WALL_FACE
	if walk_e or walk_w:
		return EDGE_V if (walk_e or walk_w) and wall_n and wall_s else WALL_FACE
	if walk_n:
		return EDGE_H
	## 双层外墙：最外圈偏顶
	if x <= 0 or y <= 0 or x >= layout.width - 1 or y >= layout.height - 1:
		return WALL_TOP
	if x == 1 or y == 1 or x == layout.width - 2 or y == layout.height - 2:
		return WALL_FACE
	return WALL_TOP


static func _noise_floor(x: int, y: int, seed_value: int) -> Vector2i:
	## 低频：用大块坐标哈希，再阈值是否落在 15% 内
	var bx := int(floor(float(x) / 4.0))
	var by := int(floor(float(y) / 4.0))
	var h := _cell_hash(seed_value, bx, by, 11)
	if (h % 100) >= 12:
		return FLOOR_BASE
	## 同一块内统一变体，避免棋盘
	var vi := h % FLOOR_VARIANTS.size()
	return FLOOR_VARIANTS[vi]


static func _detail_floor(x: int, y: int, seed_value: int) -> Vector2i:
	var h := _cell_hash(seed_value, x, y, 7)
	return FLOOR_VARIANTS[h % FLOOR_VARIANTS.size()]


static func _place_spawn(room: Node2D, layout, def: RoomDef) -> void:
	var spawn := room.get_node_or_null("PlayerSpawn") as Node2D
	if spawn == null:
		spawn = Marker2D.new()
		spawn.name = "PlayerSpawn"
		room.add_child(spawn)
	if layout.spawn_cell.x >= 0:
		spawn.position = layout.cell_center(layout.spawn_cell, TILE_PX)
	else:
		var px := float(def.width_tiles * TILE_PX)
		var py := float(def.height_tiles * TILE_PX)
		if def.width_tiles <= def.height_tiles:
			spawn.position = Vector2(px * 0.5, maxf(80.0, py * 0.22))
		else:
			spawn.position = Vector2(maxf(80.0, px * 0.22), py * 0.5)


static func _store_meta(room: Node2D, layout, variant: String, seed_value: int) -> void:
	room.set_meta("layout_variant", variant)
	room.set_meta("layout_seed", seed_value)
	room.set_meta("layout_id", layout.room_id)
	var props: Array[Vector2] = []
	for c in layout.prop_cells:
		props.append(layout.cell_center(c, TILE_PX))
	var lights: Array[Vector2] = []
	for c in layout.light_cells:
		lights.append(layout.cell_center(c, TILE_PX))
	var fgs: Array[Vector2] = []
	for c in layout.fg_cells:
		fgs.append(layout.cell_center(c, TILE_PX))
	var pillars: Array[Vector2] = []
	for c in layout.pillar_cells:
		pillars.append(layout.cell_center(c, TILE_PX))
	var doors: Array[Vector2] = []
	for c in layout.door_cells:
		doors.append(layout.cell_center(c, TILE_PX))
	var enemies: Array[Vector2] = []
	for c in layout.enemy_cells:
		enemies.append(layout.cell_center(c, TILE_PX))
	var breakables: Array[Vector2] = []
	for c in layout.breakable_cells:
		breakables.append(layout.cell_center(c, TILE_PX))
	room.set_meta("anchor_props", props)
	room.set_meta("anchor_lights", lights)
	room.set_meta("anchor_fg", fgs)
	room.set_meta("anchor_pillars", pillars)
	room.set_meta("anchor_doors", doors)
	room.set_meta("anchor_enemies", enemies)
	room.set_meta("anchor_breakables", breakables)
	## 可活动矩形：内缩 1 格，挡住门缝外逃。
	var margin := float(TILE_PX)
	var playable := Rect2(
		Vector2(margin, margin),
		Vector2(float(layout.width) * float(TILE_PX) - margin * 2.0, float(layout.height) * float(TILE_PX) - margin * 2.0)
	)
	room.set_meta("playable_rect", playable)


static func _fallback_layout(def: RoomDef):
	## 程序双层边框 + 底门 + 左上出生，保证连通。
	var w: int = def.width_tiles
	var h: int = def.height_tiles
	var lines: PackedStringArray = PackedStringArray()
	for y in h:
		var row := ""
		for x in w:
			var border := x <= 1 or y <= 1 or x >= w - 2 or y >= h - 2
			row += "#" if border else "."
		lines.append(row)
	var dx := int(w / 2) - 1
	var bottom := lines[h - 1]
	var near := lines[h - 2]
	bottom = _set_char(bottom, dx, "X")
	bottom = _set_char(bottom, dx + 1, ".")
	near = _set_char(near, dx, ".")
	near = _set_char(near, dx + 1, ".")
	lines[h - 1] = bottom
	lines[h - 2] = near
	lines[4] = _set_char(lines[4], 4, "S")
	lines[4] = _set_char(lines[4], w - 5, "E")
	lines[3] = _set_char(lines[3], 3, "L")
	lines[3] = _set_char(lines[3], w - 4, "L")
	lines[h - 4] = _set_char(lines[h - 4], 3, "D")
	lines[h - 4] = _set_char(lines[h - 4], w - 4, "D")
	var text := "\n".join(lines)
	return LayoutScript.parse(text, def.id, "fallback")


static func _set_char(row: String, x: int, ch: String) -> String:
	if x < 0 or x >= row.length():
		return row
	return row.substr(0, x) + ch + row.substr(x + 1)


static func _ensure_layer(room: Node2D, layer_name: String, collision: bool, z: int) -> TileMapLayer:
	var layer := room.get_node_or_null(layer_name) as TileMapLayer
	if layer == null:
		layer = TileMapLayer.new()
		layer.name = layer_name
		room.add_child(layer)
		if layer_name == "Ground":
			room.move_child(layer, 0)
	layer.collision_enabled = collision
	layer.z_index = z
	return layer


static func _clear_pillar_fx(room: Node2D) -> void:
	for name in ["PillarFx", "DoorMarkers", "PathLights"]:
		var host := room.get_node_or_null(name)
		if host != null:
			host.queue_free()


static func _place_door_markers(room: Node2D, layout) -> void:
	var host := Node2D.new()
	host.name = "DoorMarkers"
	host.z_index = 3
	room.add_child(host)
	var tex := load("res://assets/art/props/scroll_fire.png") as Texture2D
	for cell in layout.door_cells:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = true
		spr.position = layout.cell_center(cell, TILE_PX) + Vector2(0, -8)
		spr.scale = Vector2(2.2, 2.8)
		spr.modulate = Color(1.0, 0.85, 0.45, 0.95)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		host.add_child(spr)
	## 清房前封门：StaticBody 挡敌人/玩家溜出；清房后拆除。
	_place_door_seals(room, layout)


static func _place_door_seals(room: Node2D, layout) -> void:
	var seals := Node2D.new()
	seals.name = "DoorSeals"
	seals.z_index = 2
	room.add_child(seals)
	for cell in layout.door_cells:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = layout.cell_center(cell, TILE_PX)
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(TILE_PX, TILE_PX)
		shape.shape = rect
		body.add_child(shape)
		## 半透明门障视觉（Polygon2D，避免 Control 挂物理节点）
		var bar := Polygon2D.new()
		var half := float(TILE_PX) * 0.5
		bar.polygon = PackedVector2Array([
			Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half),
		])
		bar.color = Color(0.95, 0.55, 0.25, 0.4)
		body.add_child(bar)
		seals.add_child(body)


static func open_door_seals(room: Node) -> void:
	if room == null:
		return
	var seals := room.get_node_or_null("DoorSeals")
	if seals != null:
		seals.queue_free()


static func _place_path_lights(room: Node2D, layout) -> void:
	## 大房间视觉引导：沿 S→中心 的细节地面旁加微光（预算计入氛围灯）
	if layout.width * layout.height < 500:
		return
	var host := Node2D.new()
	host.name = "PathLights"
	host.z_index = 4
	room.add_child(host)
	var mid := Vector2i(int(layout.width / 2), int(layout.height / 2))
	var steps: Array[Vector2i] = []
	if layout.spawn_cell.x >= 0:
		steps.append(layout.spawn_cell)
	steps.append(mid)
	for cell in layout.door_cells:
		steps.append(cell)
	var tex := _soft_disk_tex()
	for i in mini(steps.size(), 3):
		var light := PointLight2D.new()
		light.name = "PathGlow%d" % i
		light.position = layout.cell_center(steps[i], TILE_PX)
		light.color = Color(1.0, 0.85, 0.55, 1.0)
		light.energy = 0.35
		light.texture = tex
		light.texture_scale = 1.2
		light.shadow_enabled = false
		host.add_child(light)


static func _soft_disk_tex() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(31.5, 31.5)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x), float(y)).distance_to(center) / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a *= a
			image.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)


static func _configure_camera(room: Node2D, def: RoomDef) -> void:
	var camera := room.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	var size := def.pixel_size()
	if camera.has_method("configure_room"):
		camera.call("configure_room", size, def.camera_mode)
	else:
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = size.x
		camera.limit_bottom = size.y
		camera.global_position = Vector2(size) * 0.5


static func _cell_hash(seed_value: int, x: int, y: int, salt: int) -> int:
	return int(hash("%d:%d:%d:%d" % [seed_value, x, y, salt])) & 0x7fffffff


static func _graybox_tileset() -> TileSet:
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_PX, TILE_PX)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)
	var image := Image.create(TILE_PX * 2, TILE_PX, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 0, TILE_PX, TILE_PX), Color(0.45, 0.48, 0.42, 1.0))
	image.fill_rect(Rect2i(TILE_PX, 0, TILE_PX, TILE_PX), Color(0.22, 0.22, 0.24, 1.0))
	var texture := ImageTexture.create_from_image(image)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	atlas.create_tile(Vector2i(0, 0))
	atlas.create_tile(Vector2i(1, 0))
	tileset.add_source(atlas, 0)
	var wall := atlas.get_tile_data(Vector2i(1, 0), 0)
	wall.add_collision_polygon(0)
	wall.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(0, 0), Vector2(TILE_PX, 0), Vector2(TILE_PX, TILE_PX), Vector2(0, TILE_PX),
	]))
	return tileset
