extends SceneTree

## H3 无头截图 → tests/out/c12_*.png

const OUT := "res://tests/out"
const ATLAS := "res://assets/art/tiles/thorn_atlas_v2.png"
const CELL := 16
const SCALE := 2
const LayoutScript = preload("res://scripts/rooms/room_layout.gd")


func _init() -> void:
	quit(0 if _run() else 1)


func _run() -> bool:
	var atlas := Image.new()
	if atlas.load(ProjectSettings.globalize_path(ATLAS)) != OK:
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var jobs: Array[Dictionary] = [
		{"id": "room_arena", "v": "a", "out": "c12_arena.png"},
		{"id": "room_corridor", "v": "a", "out": "c12_corridor.png"},
		{"id": "room_boss", "v": "a", "out": "c12_boss.png"},
		{"id": "room_pillars", "v": "a", "out": "c12_pillars.png"},
		{"id": "room_elite", "v": "a", "out": "c12_elite.png"},
		{"id": "room_treasure", "v": "a", "out": "c12_treasure.png"},
	]
	for job in jobs:
		var layout = LayoutScript.load_layout(str(job["id"]), str(job["v"]))
		if layout == null:
			push_error("missing layout")
			return false
		var img := _render(atlas, layout)
		## 小地图展开示意：右上角画框
		if str(job["out"]) == "c12_arena.png":
			_draw_minimap_inset(img, layout)
		img.save_png(ProjectSettings.globalize_path(OUT).path_join(str(job["out"])))
		print("SHOT ", job["out"], " ", img.get_width(), "x", img.get_height())
	## 单独小地图展开示意
	var layout2 = LayoutScript.load_layout("room_arena", "b")
	var mini := _render(atlas, layout2)
	_draw_minimap_inset(mini, layout2)
	mini.save_png(ProjectSettings.globalize_path(OUT).path_join("c12_minimap.png"))
	print("SHOT c12_minimap.png")
	print("CAPTURE BIGROOMS HEADLESS PASS")
	return true


func _render(atlas: Image, layout) -> Image:
	var tw: int = layout.width * CELL * SCALE
	var th: int = layout.height * CELL * SCALE
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.1, 0.12))
	for y in layout.height:
		for x in layout.width:
			var ch: String = layout.at(x, y)
			var ac := Vector2i(0, 0)
			if ch == "#" or ch == "P":
				ac = Vector2i(1, 2) if ch == "P" else (Vector2i(1, 1) if layout.is_walkable(x, y + 1) else Vector2i(0, 1))
			elif ch == "X":
				ac = Vector2i(0, 2)
			elif ch == ",":
				ac = Vector2i(1, 0)
			_blit(img, atlas, ac, Vector2i(x, y))
			if ch == "S":
				_dot(img, x, y, Color(0.2, 0.9, 0.4))
			elif ch == "E":
				_dot(img, x, y, Color(0.95, 0.3, 0.3))
			elif ch == "D" or ch == "L":
				_dot(img, x, y, Color(1.0, 0.8, 0.25))
	return img


func _draw_minimap_inset(img: Image, layout) -> void:
	var mw := mini(160, img.get_width() / 4)
	var mh := mini(100, img.get_height() / 4)
	var ox := img.get_width() - mw - 8
	var oy := 8
	for y in mh:
		for x in mw:
			img.set_pixel(ox + x, oy + y, Color(0.05, 0.06, 0.08, 0.85))
	var sx := float(mw - 4) / float(layout.width)
	var sy := float(mh - 4) / float(layout.height)
	for y in layout.height:
		for x in layout.width:
			if layout.at(x, y) != "#":
				continue
			var px := ox + 2 + int(float(x) * sx)
			var py := oy + 2 + int(float(y) * sy)
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, Color(0.6, 0.65, 0.8))


func _blit(dst: Image, atlas: Image, cell: Vector2i, grid: Vector2i) -> void:
	var region := atlas.get_region(Rect2i(cell.x * CELL, cell.y * CELL, CELL, CELL))
	region.resize(CELL * SCALE, CELL * SCALE, Image.INTERPOLATE_NEAREST)
	dst.blit_rect(region, Rect2i(0, 0, region.get_width(), region.get_height()), Vector2i(grid.x * CELL * SCALE, grid.y * CELL * SCALE))


func _dot(dst: Image, gx: int, gy: int, color: Color) -> void:
	var cx := gx * CELL * SCALE + CELL
	var cy := gy * CELL * SCALE + CELL
	for y in range(cy - 3, cy + 4):
		for x in range(cx - 3, cx + 4):
			if x >= 0 and y >= 0 and x < dst.get_width() and y < dst.get_height():
				if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= 10:
					dst.set_pixel(x, y, color)
