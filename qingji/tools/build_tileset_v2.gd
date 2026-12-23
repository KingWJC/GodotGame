extends SceneTree

## H2 TileSet v2 生成器 → assets/art/tiles/thorn_atlas_v2.png + data/tilesets/thorn_v2.tres
## 选型：Ninja Adventure（主）+ Kenney Tiny Dungeon（补墙/门）
## 世界格 32px；图集 cell 16px（Nearest ×2，无模糊）。
##
## 图集布局（16px 格坐标 → atlas_coords）：
##   行0 地面： (0,0) base
##            (1,0)..(7,0) 变体×7（污渍/裂纹/苔藓/碎石/水渍/浅斑/深斑）
##   行1 墙：   (0,1) wall_top（无碰撞）
##            (1,1) wall_face（碰撞）
##            (2,1) corner_tl  (3,1) corner_tr  (4,1) corner_bl  (5,1) corner_br
##            (6,1) edge_h     (7,1) edge_v
##   行2 装饰：(0,2) door  (1,2) pillar  (2,2) brazier  (3,2) step  (4,2) flag
##
## 源坐标（16px 格，写入时 blit）：
##   Ninja TilesetFloor.png   base(2,1) v(3,1)(1,2)(4,2)(2,3)(5,1)(3,2)(6,2)
##   Ninja TilesetRelief.png  top(4,0) face(3,0) corner-ish(2,0)(5,0) edge(3,1)(4,1)
##   Kenney tilemap_packed    door(6,3) pillar(8,5) brazier(9,5) step(4,4) flag(10,2)
##   变体不足时用程序叠色/裂纹，不引入未登记素材。

const CELL := 16
const TILE_PX := 32
const ATLAS_W := 8
const ATLAS_H := 3
const OUT_ATLAS := "res://assets/art/tiles/thorn_atlas_v2.png"
const OUT_TILESET := "res://data/tilesets/thorn_v2.tres"

## atlas_coords 常量（供 room_builder 引用同名语义）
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
const DOOR := Vector2i(0, 2)
const PILLAR := Vector2i(1, 2)
const BRAZIER := Vector2i(2, 2)
const STEP := Vector2i(3, 2)
const FLAG := Vector2i(4, 2)


func _init() -> void:
	var ok := _build()
	quit(0 if ok else 1)


func _build() -> bool:
	var root := ProjectSettings.globalize_path("res://")
	var floor_src := _load_abs(root.path_join("assets/art/tiles/tileset_floor.png"))
	var relief_src := _load_abs(root.path_join("assets/art/tiles/tileset_relief.png"))
	var kenney := _load_abs(root.path_join("_assets_src/kenney/tiny-dungeon/Tilemap/tilemap_packed.png"))
	if floor_src == null or relief_src == null:
		push_error("missing Ninja floor/relief in assets/art/tiles")
		return false

	var atlas := Image.create(ATLAS_W * CELL, ATLAS_H * CELL, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))

	## --- 地面 ---
	## 优先 Kenney 静音沙地作 base（Ninja Floor(2,1) 竖纹过花）；变体仍用 Ninja 轻染色
	if kenney != null:
		_blit(atlas, kenney, Vector2i(1, 4), Vector2i(0, 0))
		_soften_floor(atlas, Vector2i(0, 0))
	else:
		_blit(atlas, floor_src, Vector2i(2, 1), Vector2i(0, 0))
		_soften_floor(atlas, Vector2i(0, 0))
	var floor_cells: Array[Vector2i] = [
		Vector2i(3, 1), Vector2i(1, 2), Vector2i(4, 2), Vector2i(2, 3),
		Vector2i(5, 1), Vector2i(3, 2), Vector2i(6, 2),
	]
	for i in floor_cells.size():
		## 从 base 复制再轻染，保证变体与 base 同族、低对比
		_copy_cell(atlas, Vector2i(0, 0), Vector2i(i + 1, 0))
		_tint_cell(atlas, Vector2i(i + 1, 0), _variant_tint(i))
		_speckle_cell(atlas, Vector2i(i + 1, 0), i)

	## --- 墙：Kenney 石墙顶/面（层次清晰）+ Ninja Relief 作角/边补充 ---
	if kenney != null:
		_blit(atlas, kenney, Vector2i(1, 0), WALL_TOP)
		_blit(atlas, kenney, Vector2i(1, 1), WALL_FACE)
		_blit(atlas, kenney, Vector2i(0, 0), CORNER_TL)
		_blit(atlas, kenney, Vector2i(2, 0), CORNER_TR)
		_blit(atlas, kenney, Vector2i(0, 2), CORNER_BL)
		_blit(atlas, kenney, Vector2i(2, 2), CORNER_BR)
		_blit(atlas, kenney, Vector2i(1, 2), EDGE_H)
		_blit(atlas, kenney, Vector2i(0, 1), EDGE_V)
	else:
		_blit(atlas, relief_src, Vector2i(4, 0), WALL_TOP)
		_blit(atlas, relief_src, Vector2i(3, 0), WALL_FACE)
		_blit(atlas, relief_src, Vector2i(2, 0), CORNER_TL)
		_blit(atlas, relief_src, Vector2i(5, 0), CORNER_TR)
		_blit(atlas, relief_src, Vector2i(2, 1), CORNER_BL)
		_blit(atlas, relief_src, Vector2i(5, 1), CORNER_BR)
		_blit(atlas, relief_src, Vector2i(3, 1), EDGE_H)
		_blit(atlas, relief_src, Vector2i(4, 1), EDGE_V)
	_tint_cell(atlas, WALL_TOP, Color(1.15, 1.12, 1.05, 1.0))
	_draw_top_edge(atlas, WALL_TOP)
	_tint_cell(atlas, WALL_FACE, Color(0.75, 0.78, 0.88, 1.0))
	_draw_face_band(atlas, WALL_FACE)


	## --- 门/柱/火盆等：优先 Kenney，缺则程序块 ---
	if kenney != null:
		_blit(atlas, kenney, Vector2i(6, 3), DOOR)
		_blit(atlas, kenney, Vector2i(8, 5), PILLAR)
		_blit(atlas, kenney, Vector2i(9, 5), BRAZIER)
		_blit(atlas, kenney, Vector2i(4, 4), STEP)
		_blit(atlas, kenney, Vector2i(10, 2), FLAG)
	else:
		_fill_cell(atlas, DOOR, Color(0.35, 0.22, 0.12))
		_fill_cell(atlas, PILLAR, Color(0.4, 0.38, 0.36))
		_fill_cell(atlas, BRAZIER, Color(0.7, 0.35, 0.15))
		_fill_cell(atlas, STEP, Color(0.45, 0.42, 0.4))
		_fill_cell(atlas, FLAG, Color(0.55, 0.2, 0.2))

	var abs_atlas := ProjectSettings.globalize_path(OUT_ATLAS)
	DirAccess.make_dir_recursive_absolute(abs_atlas.get_base_dir())
	var err := atlas.save_png(abs_atlas)
	if err != OK:
		push_error("save atlas failed %d" % err)
		return false
	print("ATLAS_V2 %s %dx%d" % [OUT_ATLAS, atlas.get_width(), atlas.get_height()])

	var texture := ImageTexture.create_from_image(atlas)
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_PX, TILE_PX)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1) ## world
	tileset.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(CELL, CELL)
	## 创建全部格
	for y in ATLAS_H:
		for x in ATLAS_W:
			if y == 2 and x > 4:
				continue
			source.create_tile(Vector2i(x, y))
	tileset.add_source(source, 0)

	## 碰撞：仅墙面/角/边/柱（墙顶无碰撞）
	var solid: Array[Vector2i] = [
		WALL_FACE, CORNER_TL, CORNER_TR, CORNER_BL, CORNER_BR, EDGE_H, EDGE_V, PILLAR,
	]
	for cell in solid:
		var data := source.get_tile_data(cell, 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(0, 0), Vector2(TILE_PX, 0), Vector2(TILE_PX, TILE_PX), Vector2(0, TILE_PX),
		]))

	err = ResourceSaver.save(tileset, OUT_TILESET)
	if err != OK:
		push_error("save tileset failed %d" % err)
		return false
	print("TILESET_V2 %s" % OUT_TILESET)
	return true


func _variant_tint(i: int) -> Color:
	## 变体对比压低，避免成片「花斑」
	match i:
		0: return Color(1.0, 0.97, 0.93, 1.0) ## 污渍
		1: return Color(0.96, 0.96, 0.98, 1.0) ## 裂纹
		2: return Color(0.94, 1.0, 0.93, 1.0) ## 苔藓
		3: return Color(0.98, 0.95, 0.92, 1.0) ## 碎石
		4: return Color(0.93, 0.96, 1.0, 1.0) ## 水渍
		5: return Color(1.02, 1.0, 0.97, 1.0)
		_: return Color(0.97, 0.96, 0.94, 1.0)


func _draw_top_edge(atlas: Image, cell: Vector2i) -> void:
	var ox := cell.x * CELL
	var oy := cell.y * CELL
	for x in CELL:
		atlas.set_pixel(ox + x, oy + 0, Color(0.95, 0.92, 0.85, 1.0))
		atlas.set_pixel(ox + x, oy + 1, Color(0.85, 0.82, 0.75, 1.0))


func _draw_face_band(atlas: Image, cell: Vector2i) -> void:
	var ox := cell.x * CELL
	var oy := cell.y * CELL
	for x in CELL:
		atlas.set_pixel(ox + x, oy + CELL - 2, Color(0.25, 0.28, 0.35, 1.0))
		atlas.set_pixel(ox + x, oy + CELL - 1, Color(0.15, 0.16, 0.2, 1.0))



func _blit(dst: Image, src: Image, src_cell: Vector2i, dst_cell: Vector2i) -> void:
	var sx := src_cell.x * CELL
	var sy := src_cell.y * CELL
	if sx + CELL > src.get_width() or sy + CELL > src.get_height():
		sx = clampi(sx, 0, maxi(src.get_width() - CELL, 0))
		sy = clampi(sy, 0, maxi(src.get_height() - CELL, 0))
	var region := src.get_region(Rect2i(sx, sy, CELL, CELL))
	dst.blit_rect(region, Rect2i(0, 0, CELL, CELL), Vector2i(dst_cell.x * CELL, dst_cell.y * CELL))


func _tint_cell(atlas: Image, cell: Vector2i, tint: Color) -> void:
	var ox := cell.x * CELL
	var oy := cell.y * CELL
	for y in CELL:
		for x in CELL:
			var c := atlas.get_pixel(ox + x, oy + y)
			if c.a < 0.05:
				continue
			atlas.set_pixel(ox + x, oy + y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a))


func _fill_cell(atlas: Image, cell: Vector2i, color: Color) -> void:
	atlas.fill_rect(Rect2i(cell.x * CELL, cell.y * CELL, CELL, CELL), color)


func _copy_cell(atlas: Image, src_cell: Vector2i, dst_cell: Vector2i) -> void:
	var region := atlas.get_region(Rect2i(src_cell.x * CELL, src_cell.y * CELL, CELL, CELL))
	atlas.blit_rect(region, Rect2i(0, 0, CELL, CELL), Vector2i(dst_cell.x * CELL, dst_cell.y * CELL))


func _soften_floor(atlas: Image, cell: Vector2i) -> void:
	## 压低对比，减少竖纹/花斑感
	var ox := cell.x * CELL
	var oy := cell.y * CELL
	var acc := Color(0, 0, 0, 0)
	var n := 0
	for y in CELL:
		for x in CELL:
			var c := atlas.get_pixel(ox + x, oy + y)
			if c.a < 0.05:
				continue
			acc += c
			n += 1
	if n <= 0:
		return
	var avg := acc / float(n)
	for y in CELL:
		for x in CELL:
			var c2 := atlas.get_pixel(ox + x, oy + y)
			if c2.a < 0.05:
				continue
			var mixed := c2.lerp(avg, 0.55)
			atlas.set_pixel(ox + x, oy + y, mixed)


func _speckle_cell(atlas: Image, cell: Vector2i, salt: int) -> void:
	var ox := cell.x * CELL
	var oy := cell.y * CELL
	for i in 5:
		var px := (salt * 3 + i * 5) % CELL
		var py := (salt * 7 + i * 2) % CELL
		var c := atlas.get_pixel(ox + px, oy + py)
		atlas.set_pixel(ox + px, oy + py, c.darkened(0.08))


func _load_abs(path: String) -> Image:
	if not FileAccess.file_exists(path):
		push_warning("missing %s" % path)
		return null
	var img := Image.new()
	if img.load(path) != OK:
		push_warning("load fail %s" % path)
		return null
	return img
