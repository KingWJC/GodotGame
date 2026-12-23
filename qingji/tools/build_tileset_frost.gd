extends SceneTree

## H6：寒霜 TileSet —— 基于 thorn_atlas_v2 冷色重映射 + 冰蓝叠色（独立图集，非简单滤镜整房）。
## 输出：assets/art/tiles/frost_atlas_v2.png + data/tilesets/frost_v2.tres

const CELL := 16
const OUT_ATLAS := "res://assets/art/tiles/frost_atlas_v2.png"
const OUT_TILESET := "res://data/tilesets/frost_v2.tres"
const SRC_ATLAS := "res://assets/art/tiles/thorn_atlas_v2.png"


func _init() -> void:
	quit(0 if _build() else 1)


func _build() -> bool:
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC_ATLAS))
	if src == null:
		push_error("missing %s" % SRC_ATLAS)
		return false
	var atlas := src.duplicate()
	## 冷色重映射：抬蓝、压暖、略增亮；墙面再偏青
	for y in atlas.get_height():
		for x in atlas.get_width():
			var c: Color = atlas.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var row: int = int(y / CELL)
			var cool: Color = Color(
				clampf(c.r * 0.55 + 0.12, 0.0, 1.0),
				clampf(c.g * 0.72 + 0.18, 0.0, 1.0),
				clampf(c.b * 0.95 + 0.28, 0.0, 1.0),
				c.a
			)
			if row == 1:
				## 墙：更冷更暗
				cool = Color(cool.r * 0.85, cool.g * 0.9, mini(1.0, cool.b * 1.05), c.a)
			elif row == 0:
				## 冰面感：略提亮 + 青白
				cool = cool.lerp(Color(0.72, 0.88, 1.0, c.a), 0.22)
			atlas.set_pixel(x, y, cool)
	## 冰裂纹叠层（程序，不另引素材）
	for i in 12:
		var cx: int = (i * 37) % atlas.get_width()
		var cy: int = (i * 19) % CELL
		_crack(atlas, cx, cy)

	var abs_out := ProjectSettings.globalize_path(OUT_ATLAS)
	atlas.save_png(abs_out)
	print("FROST_ATLAS ", abs_out)

	## 复用 thorn_v2 的物理配置：直接复制资源再换图
	var base_ts := load("res://data/tilesets/thorn_v2.tres") as TileSet
	if base_ts == null:
		push_error("missing thorn_v2.tres")
		return false
	var ts := base_ts.duplicate(true) as TileSet
	var tex := ImageTexture.create_from_image(atlas)
	## 写盘后再用 load；先保存 atlas 纹理到同路径
	ResourceSaver.save(tex, OUT_ATLAS.replace(".png", "_tex.tres"))
	## TileSet 源 0 换纹理
	var src0 := ts.get_source(0) as TileSetAtlasSource
	if src0 != null:
		src0.texture = tex
	var err := ResourceSaver.save(ts, OUT_TILESET)
	print("FROST_TILESET err=", err)
	return err == OK


func _crack(img: Image, x: int, y: int) -> void:
	for i in 5:
		var px: int = clampi(x + i, 0, img.get_width() - 1)
		var py: int = clampi(y + (i % 2), 0, CELL - 1)
		var c: Color = img.get_pixel(px, py)
		if c.a < 0.1:
			continue
		img.set_pixel(px, py, c.lerp(Color(0.85, 0.95, 1.0, c.a), 0.55))
