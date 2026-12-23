extends SceneTree

## Headless 出 c11 样板图：直接按 layout + thorn_atlas 拼图（不依赖窗口）。

const OUT := "res://tests/out"
const CELL := 16
const SCALE := 2
const ATLAS := "res://assets/art/tiles/thorn_atlas_v2.png"
const LayoutScript = preload("res://scripts/rooms/room_layout.gd")

const FLOOR_BASE := Vector2i(0, 0)
const WALL_TOP := Vector2i(0, 1)
const WALL_FACE := Vector2i(1, 1)
const CORNER_TL := Vector2i(2, 1)
const DOOR := Vector2i(0, 2)
const PILLAR := Vector2i(1, 2)


func _init() -> void:
	var ok := _run()
	quit(0 if ok else 1)


func _run() -> bool:
	var atlas := Image.new()
	if atlas.load(ProjectSettings.globalize_path(ATLAS)) != OK:
		push_error("atlas missing")
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var jobs: Array[Dictionary] = [
		{"id": "room_arena", "v": "a", "out": "c11_arena_a.png"},
		{"id": "room_arena", "v": "b", "out": "c11_arena_b.png"},
		{"id": "room_arena", "v": "c", "out": "c11_arena_c.png"},
		{"id": "room_pillars", "v": "a", "out": "c11_pillars.png"},
		{"id": "room_corridor", "v": "a", "out": "c11_corridor.png"},
		{"id": "room_elite", "v": "a", "out": "c11_elite.png"},
		{"id": "room_treasure", "v": "a", "out": "c11_treasure.png"},
		{"id": "room_shop", "v": "a", "out": "c11_shop.png"},
		{"id": "room_fountain", "v": "a", "out": "c11_fountain.png"},
		{"id": "room_boss", "v": "a", "out": "c11_boss.png"},
	]
	for job in jobs:
		var layout = LayoutScript.load_layout(str(job["id"]), str(job["v"]))
		if layout == null:
			push_error("layout %s/%s" % [job["id"], job["v"]])
			return false
		var img := _render(atlas, layout)
		var path := ProjectSettings.globalize_path(OUT).path_join(str(job["out"]))
		img.save_png(path)
		print("SHOT ", job["out"], " ", img.get_width(), "x", img.get_height())
	print("CAPTURE ART HEADLESS PASS")
	return true


func _render(atlas: Image, layout) -> Image:
	var tw: int = layout.width * CELL * SCALE
	var th: int = layout.height * CELL * SCALE
	## 缩到最大边适合查看：若过大则整图仍按真实像素保存
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.12, 0.12, 0.14, 1.0))
	for y in layout.height:
		for x in layout.width:
			var ch: String = layout.at(x, y)
			var atlas_cell := FLOOR_BASE
			if ch == "#" or ch == "P":
				atlas_cell = PILLAR if ch == "P" else _wall(layout, x, y)
			elif ch == "X":
				atlas_cell = DOOR
			elif ch == ",":
				atlas_cell = Vector2i(1 + ((x + y) % 7), 0)
			else:
				atlas_cell = FLOOR_BASE
			_blit(img, atlas, atlas_cell, Vector2i(x, y))
			## 角色剪影占位：S / E
			if ch == "S" or ch == "E":
				_mark(img, Vector2i(x, y), Color(0.2, 0.85, 0.35, 1.0) if ch == "S" else Color(0.9, 0.25, 0.25, 1.0))
			if ch == "D" or ch == "L":
				_mark(img, Vector2i(x, y), Color(1.0, 0.75, 0.2, 1.0))
	return img


func _wall(layout, x: int, y: int) -> Vector2i:
	if layout.is_walkable(x, y + 1):
		return WALL_FACE
	if x <= 0 or y <= 0 or x >= layout.width - 1 or y >= layout.height - 1:
		return WALL_TOP
	if not layout.is_wall(x - 1, y) and not layout.is_wall(x, y - 1):
		return CORNER_TL
	return WALL_TOP


func _blit(dst: Image, atlas: Image, cell: Vector2i, grid: Vector2i) -> void:
	var region := atlas.get_region(Rect2i(cell.x * CELL, cell.y * CELL, CELL, CELL))
	region.resize(CELL * SCALE, CELL * SCALE, Image.INTERPOLATE_NEAREST)
	dst.blit_rect(region, Rect2i(0, 0, region.get_width(), region.get_height()), Vector2i(grid.x * CELL * SCALE, grid.y * CELL * SCALE))


func _mark(dst: Image, grid: Vector2i, color: Color) -> void:
	var cx := grid.x * CELL * SCALE + CELL
	var cy := grid.y * CELL * SCALE + CELL
	for y in range(cy - 4, cy + 5):
		for x in range(cx - 4, cx + 5):
			if x >= 0 and y >= 0 and x < dst.get_width() and y < dst.get_height():
				if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= 16:
					dst.set_pixel(x, y, color)
