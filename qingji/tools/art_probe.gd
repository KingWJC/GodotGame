extends SceneTree

## H1 一次性美术探针：从 _assets_src 图集拼 640×360 房间样板。
## 不改正式 room_builder / 游戏逻辑。用法：
##   & $godot --headless --path . --script res://tools/art_probe.gd

const OUT_DIR := "res://tests/out/art_probe"
const W := 640
const H := 360
const CELL := 16
const SCALE := 2 ## 16px 源 → 32px 显示，铺满约 20×11 格


func _init() -> void:
	var ok := _run()
	quit(0 if ok else 1)


func _run() -> bool:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	var root := ProjectSettings.globalize_path("res://")
	var src := root.path_join("_assets_src")
	var ninja_ts := src.path_join("ninja/Tilesets")
	var ninja_items := src.path_join("ninja/Items")
	var ninja_actor := src.path_join("ninja/Actor")
	var kenney_td := src.path_join("kenney/tiny-dungeon/Tilemap/tilemap_packed.png")
	var kenney_rpg := src.path_join("kenney/roguelike-rpg-pack/Spritesheet/roguelikeSheet_transparent.png")
	var buch := src.path_join("buch/dungeon_tiles_0.png")

	var player := _load(ninja_actor.path_join("player_idle.png"))
	var enemy := _load(ninja_actor.path_join("enemy_bamboo.png"))
	var crate := _load(ninja_items.path_join("crate.png"))
	var pot := _load(ninja_items.path_join("pot.png"))
	var skull := _load(ninja_items.path_join("skull.png"))
	var chest := _load(ninja_items.path_join("chest.png"))

	var results: Array[String] = []

	# 1) Ninja 综合：墙顶+墙面+角+门+地面+道具簇+角色
	var nature := _load(ninja_ts.path_join("TilesetNature.png"))
	var relief := _load(ninja_ts.path_join("TilesetRelief.png"))
	var floor_a := _load(ninja_ts.path_join("TilesetFloor.png"))
	var abandoned := _load(ninja_ts.path_join("TilesetVillageAbandoned.png"))
	if nature and relief and floor_a:
		var img := _compose_ninja_room(
			floor_a, relief, nature, abandoned,
			player, enemy, crate, pot, skull, chest,
			Color(0.35, 0.42, 0.22), ## 青棘苔藓底色提示
			"thorn"
		)
		_save(img, "probe_ninja_floor_wall.png", results)

	# 2) 青棘残垣主题（Ninja Nature + Abandoned）
	if nature and abandoned and floor_a:
		var img2 := _compose_theme_room(
			floor_a, Vector2i(2, 1),
			nature, Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2),
			abandoned, Vector2i(2, 3),
			player, enemy, crate, pot, skull,
			Color(0.28, 0.36, 0.18),
			"青棘残垣 · Ninja Nature/Abandoned"
		)
		_save(img2, "probe_theme_thorn_ruins.png", results)

	# 3) 寒霜冰窖主题（Dungeon + Temple 冷色）
	var dungeon := _load(ninja_ts.path_join("TilesetDungeon.png"))
	var temple := _load(ninja_ts.path_join("TilesetTemple.png"))
	var element := _load(ninja_ts.path_join("TilesetElement.png"))
	if dungeon and temple:
		var img3 := _compose_theme_room(
			dungeon, Vector2i(1, 1),
			temple, Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
			element if element else temple, Vector2i(1, 0),
			player, enemy, crate, pot, skull,
			Color(0.18, 0.28, 0.42),
			"寒霜冰窖 · Ninja Dungeon/Temple"
		)
		_save(img3, "probe_theme_frost_crypt.png", results)

	# 4) Kenney Tiny Dungeon
	var td := _load(kenney_td)
	if td:
		var img4 := _compose_kenney_tiny(td, player, enemy, crate, pot)
		_save(img4, "probe_kenney_tiny_dungeon.png", results)

	# 5) Kenney Roguelike RPG pack
	var rpg := _load(kenney_rpg)
	if rpg:
		var img5 := _compose_kenney_rpg(rpg, player, enemy, crate, pot, chest)
		_save(img5, "probe_kenney_rpg.png", results)

	# 6) Buch dungeon
	var buch_img := _load(buch)
	if buch_img:
		var img6 := _compose_buch(buch_img, player, enemy, crate, pot)
		_save(img6, "probe_buch.png", results)

	print("ART_PROBE done count=%d out=%s" % [results.size(), abs_out])
	for r in results:
		print("  ", r)
	return results.size() >= 3


func _compose_ninja_room(
	floor_img: Image, relief_img: Image, nature_img: Image, abandoned_img: Image,
	player: Image, enemy: Image, crate: Image, pot: Image, skull: Image, chest: Image,
	tint: Color, _tag: String
) -> Image:
	var canvas := _blank(tint)
	var cols := W / (CELL * SCALE)
	var rows := H / (CELL * SCALE)
	# 地面
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			var fx := 2 + (x % 3)
			var fy := 1 + (y % 2)
			_blit_tile(canvas, floor_img, Vector2i(fx, fy), Vector2i(x, y))
	# 墙：顶行用 relief 顶，侧面用 nature/abandoned
	for x in range(cols):
		_blit_tile(canvas, relief_img, Vector2i(4, 0), Vector2i(x, 0)) ## 墙顶
		_blit_tile(canvas, relief_img, Vector2i(3, 1), Vector2i(x, rows - 1))
	for y in range(1, rows - 1):
		_blit_tile(canvas, relief_img, Vector2i(3, 0), Vector2i(0, y))
		_blit_tile(canvas, relief_img, Vector2i(4, 1), Vector2i(cols - 1, y))
	# 角
	_blit_tile(canvas, relief_img, Vector2i(2, 0), Vector2i(0, 0))
	_blit_tile(canvas, relief_img, Vector2i(5, 0), Vector2i(cols - 1, 0))
	# 门（底边中）
	var door_x := cols / 2
	_blit_tile(canvas, nature_img, Vector2i(8, 4), Vector2i(door_x, rows - 1))
	_blit_tile(canvas, nature_img, Vector2i(9, 4), Vector2i(door_x + 1, rows - 1))
	# 道具簇
	_blit_sprite(canvas, crate, Vector2i(4, 4))
	_blit_sprite(canvas, pot, Vector2i(5, 4))
	_blit_sprite(canvas, skull, Vector2i(6, 5))
	_blit_sprite(canvas, chest, Vector2i(14, 3))
	if abandoned_img:
		_blit_tile(canvas, abandoned_img, Vector2i(3, 2), Vector2i(3, 7))
		_blit_tile(canvas, abandoned_img, Vector2i(4, 2), Vector2i(4, 7))
	# 角色/敌人剪影（取 idle 第一帧 16×16）
	_blit_actor_frame(canvas, player, Vector2i(9, 6), Vector2i(16, 16))
	_blit_actor_frame(canvas, enemy, Vector2i(12, 5), Vector2i(16, 16))
	_label(canvas, "Ninja · floor+wall+door+props")
	return canvas


func _compose_theme_room(
	floor_img: Image, floor_cell: Vector2i,
	wall_img: Image, wall_top: Vector2i, wall_side: Vector2i, wall_corner: Vector2i,
	prop_atlas: Image, prop_cell: Vector2i,
	player: Image, enemy: Image, crate: Image, pot: Image, skull: Image,
	tint: Color, title: String
) -> Image:
	var canvas := _blank(tint)
	var cols := W / (CELL * SCALE)
	var rows := H / (CELL * SCALE)
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			var c := Vector2i(floor_cell.x + (x + y) % 2, floor_cell.y)
			_blit_tile(canvas, floor_img, c, Vector2i(x, y))
	for x in range(cols):
		_blit_tile(canvas, wall_img, wall_top, Vector2i(x, 0))
		_blit_tile(canvas, wall_img, wall_side, Vector2i(x, rows - 1))
	for y in range(rows):
		_blit_tile(canvas, wall_img, wall_side, Vector2i(0, y))
		_blit_tile(canvas, wall_img, wall_corner, Vector2i(cols - 1, y))
	_blit_tile(canvas, wall_img, wall_corner, Vector2i(0, 0))
	# 门洞
	_fill_rect(canvas, Rect2i((cols / 2) * CELL * SCALE, (rows - 1) * CELL * SCALE, CELL * SCALE * 2, CELL * SCALE), tint.darkened(0.2))
	_blit_tile(canvas, prop_atlas, prop_cell, Vector2i(3, 3))
	_blit_tile(canvas, prop_atlas, prop_cell, Vector2i(15, 7))
	_blit_sprite(canvas, crate, Vector2i(5, 5))
	_blit_sprite(canvas, pot, Vector2i(6, 5))
	_blit_sprite(canvas, skull, Vector2i(13, 4))
	_blit_actor_frame(canvas, player, Vector2i(9, 6), Vector2i(16, 16))
	_blit_actor_frame(canvas, enemy, Vector2i(11, 6), Vector2i(16, 16))
	_label(canvas, title)
	return canvas


func _compose_kenney_tiny(atlas: Image, player: Image, enemy: Image, crate: Image, pot: Image) -> Image:
	var canvas := _blank(Color(0.12, 0.12, 0.16))
	var cols := W / (CELL * SCALE)
	var rows := H / (CELL * SCALE)
	# tilemap_packed：约 12×11 的 16px 格；地板常在偏中下
	var floor_cell := Vector2i(1, 4)
	var wall_top := Vector2i(1, 0)
	var wall_side := Vector2i(0, 1)
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			_blit_tile(canvas, atlas, Vector2i(floor_cell.x + (x % 2), floor_cell.y), Vector2i(x, y))
	for x in range(cols):
		_blit_tile(canvas, atlas, wall_top, Vector2i(x, 0))
		_blit_tile(canvas, atlas, Vector2i(1, 2), Vector2i(x, rows - 1))
	for y in range(1, rows - 1):
		_blit_tile(canvas, atlas, wall_side, Vector2i(0, y))
		_blit_tile(canvas, atlas, Vector2i(2, 1), Vector2i(cols - 1, y))
	# 门
	_blit_tile(canvas, atlas, Vector2i(7, 3), Vector2i(cols / 2, rows - 1))
	# 道具：图集内柱/桶
	_blit_tile(canvas, atlas, Vector2i(8, 5), Vector2i(4, 4))
	_blit_tile(canvas, atlas, Vector2i(9, 5), Vector2i(5, 4))
	_blit_sprite(canvas, crate, Vector2i(14, 5))
	_blit_sprite(canvas, pot, Vector2i(15, 5))
	_blit_actor_frame(canvas, player, Vector2i(9, 6), Vector2i(16, 16))
	_blit_actor_frame(canvas, enemy, Vector2i(12, 6), Vector2i(16, 16))
	_label(canvas, "Kenney Tiny Dungeon 16×16")
	return canvas


func _compose_kenney_rpg(atlas: Image, player: Image, enemy: Image, crate: Image, pot: Image, chest: Image) -> Image:
	var canvas := _blank(Color(0.10, 0.14, 0.12))
	var cols := W / (CELL * SCALE)
	var rows := H / (CELL * SCALE)
	# roguelikeSheet：16×16，透明底；常见地板行在中部
	var floor_cell := Vector2i(1, 0)
	var wall_cell := Vector2i(16, 0)
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			_blit_tile(canvas, atlas, Vector2i(floor_cell.x + ((x + y) % 3), floor_cell.y), Vector2i(x, y))
	for x in range(cols):
		_blit_tile(canvas, atlas, wall_cell, Vector2i(x, 0))
		_blit_tile(canvas, atlas, Vector2i(16, 1), Vector2i(x, rows - 1))
	for y in range(1, rows - 1):
		_blit_tile(canvas, atlas, Vector2i(17, 0), Vector2i(0, y))
		_blit_tile(canvas, atlas, Vector2i(18, 0), Vector2i(cols - 1, y))
	_blit_tile(canvas, atlas, Vector2i(5, 10), Vector2i(cols / 2, rows - 1)) ## 门类
	_blit_tile(canvas, atlas, Vector2i(8, 6), Vector2i(4, 3))
	_blit_tile(canvas, atlas, Vector2i(9, 6), Vector2i(5, 3))
	_blit_sprite(canvas, crate, Vector2i(7, 6))
	_blit_sprite(canvas, pot, Vector2i(8, 6))
	_blit_sprite(canvas, chest, Vector2i(14, 4))
	_blit_actor_frame(canvas, player, Vector2i(10, 6), Vector2i(16, 16))
	_blit_actor_frame(canvas, enemy, Vector2i(12, 5), Vector2i(16, 16))
	_label(canvas, "Kenney Roguelike RPG Pack")
	return canvas


func _compose_buch(atlas: Image, player: Image, enemy: Image, crate: Image, pot: Image) -> Image:
	var canvas := _blank(Color(0.08, 0.08, 0.10))
	var cols := W / (CELL * SCALE)
	var rows := H / (CELL * SCALE)
	# Buch 图集不规则；用左上区域常见地/墙格
	var floor_cell := Vector2i(1, 1)
	var wall_cell := Vector2i(0, 0)
	for y in range(1, rows - 1):
		for x in range(1, cols - 1):
			_blit_tile(canvas, atlas, Vector2i(floor_cell.x + (x % 2), floor_cell.y + (y % 2)), Vector2i(x, y))
	for x in range(cols):
		_blit_tile(canvas, atlas, wall_cell, Vector2i(x, 0))
		_blit_tile(canvas, atlas, Vector2i(1, 0), Vector2i(x, rows - 1))
	for y in range(1, rows - 1):
		_blit_tile(canvas, atlas, Vector2i(0, 1), Vector2i(0, y))
		_blit_tile(canvas, atlas, Vector2i(2, 1), Vector2i(cols - 1, y))
	_blit_tile(canvas, atlas, Vector2i(6, 3), Vector2i(cols / 2, rows - 1))
	_blit_tile(canvas, atlas, Vector2i(4, 5), Vector2i(4, 4))
	_blit_tile(canvas, atlas, Vector2i(5, 5), Vector2i(5, 4))
	_blit_sprite(canvas, crate, Vector2i(14, 6))
	_blit_sprite(canvas, pot, Vector2i(15, 6))
	_blit_actor_frame(canvas, player, Vector2i(9, 6), Vector2i(16, 16))
	_blit_actor_frame(canvas, enemy, Vector2i(11, 5), Vector2i(16, 16))
	_label(canvas, "Buch Dungeon tileset (OGA CC0)")
	return canvas


func _blank(tint: Color) -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	return img


func _blit_tile(dst: Image, atlas: Image, cell: Vector2i, grid: Vector2i) -> void:
	if atlas == null:
		return
	var src_rect := Rect2i(cell.x * CELL, cell.y * CELL, CELL, CELL)
	if src_rect.position.x + CELL > atlas.get_width() or src_rect.position.y + CELL > atlas.get_height():
		src_rect.position = Vector2i(
			clampi(src_rect.position.x, 0, maxi(atlas.get_width() - CELL, 0)),
			clampi(src_rect.position.y, 0, maxi(atlas.get_height() - CELL, 0))
		)
	var tile := atlas.get_region(src_rect)
	tile.resize(CELL * SCALE, CELL * SCALE, Image.INTERPOLATE_NEAREST)
	var pos := Vector2i(grid.x * CELL * SCALE, grid.y * CELL * SCALE)
	if pos.x + tile.get_width() > W or pos.y + tile.get_height() > H:
		return
	dst.blit_rect(tile, Rect2i(0, 0, tile.get_width(), tile.get_height()), pos)


func _blit_sprite(dst: Image, sprite: Image, grid: Vector2i) -> void:
	if sprite == null:
		return
	var frame := sprite
	# 若是多帧横条，取左上 16×16
	if sprite.get_width() >= CELL and sprite.get_height() >= CELL:
		frame = sprite.get_region(Rect2i(0, 0, mini(CELL, sprite.get_width()), mini(CELL, sprite.get_height())))
	frame = frame.duplicate()
	frame.resize(CELL * SCALE, CELL * SCALE, Image.INTERPOLATE_NEAREST)
	var pos := Vector2i(grid.x * CELL * SCALE, grid.y * CELL * SCALE)
	if pos.x + frame.get_width() > W or pos.y + frame.get_height() > H:
		return
	dst.blit_rect_mask(frame, frame, Rect2i(0, 0, frame.get_width(), frame.get_height()), pos)


func _blit_actor_frame(dst: Image, sheet: Image, grid: Vector2i, frame_size: Vector2i) -> void:
	if sheet == null:
		return
	var fw := mini(frame_size.x, sheet.get_width())
	var fh := mini(frame_size.y, sheet.get_height())
	var frame := sheet.get_region(Rect2i(0, 0, fw, fh))
	frame.resize(fw * SCALE, fh * SCALE, Image.INTERPOLATE_NEAREST)
	var pos := Vector2i(grid.x * CELL * SCALE, grid.y * CELL * SCALE)
	if pos.x + frame.get_width() > W or pos.y + frame.get_height() > H:
		return
	dst.blit_rect_mask(frame, frame, Rect2i(0, 0, frame.get_width(), frame.get_height()), pos)


func _fill_rect(dst: Image, rect: Rect2i, color: Color) -> void:
	for y in range(rect.position.y, mini(rect.position.y + rect.size.y, H)):
		for x in range(rect.position.x, mini(rect.position.x + rect.size.x, W)):
			dst.set_pixel(x, y, color)


func _label(dst: Image, text: String) -> void:
	## 无字体依赖：底部画一条深色条作为标题占位（真字在文件名里）
	_fill_rect(dst, Rect2i(0, H - 14, W, 14), Color(0, 0, 0, 0.65))
	# 用亮点点阵粗略标记长度，避免引入字体资源
	var n := mini(text.length(), 60)
	for i in n:
		var x := 4 + i * 4
		if x >= W - 4:
			break
		dst.set_pixel(x, H - 8, Color(0.95, 0.95, 0.85))
		dst.set_pixel(x + 1, H - 8, Color(0.95, 0.95, 0.85))
		dst.set_pixel(x, H - 7, Color(0.7, 0.7, 0.55))


func _load(path: String) -> Image:
	if not FileAccess.file_exists(path):
		push_warning("missing %s" % path)
		return null
	var img := Image.new()
	var err := img.load(path)
	if err != OK:
		push_warning("load fail %s err=%d" % [path, err])
		return null
	return img


func _save(img: Image, filename: String, results: Array[String]) -> void:
	var path := ProjectSettings.globalize_path(OUT_DIR).path_join(filename)
	var err := img.save_png(path)
	if err != OK:
		push_error("save fail %s err=%d" % [path, err])
		return
	results.append(filename)
	print("SAVED ", filename, " ", img.get_width(), "x", img.get_height())
