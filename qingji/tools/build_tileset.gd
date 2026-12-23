extends SceneTree

## 生成 ruins_atlas + data/tilesets/ruins.tres。
## Attempt 2（当前）：用已验证的 16px 图集（由旧 32px 泥土/草/墙 NN 缩小），
## 对应源素材坐标记录如下（TilesetFloor / TilesetRelief，16px 格）：
##   floor0 泥 (2,1) 附近实心；floor1 草斑；floor2 浅泥；
##   wall0 Relief(4,0) 竖纹；wall1 Relief(3,0) 苔边墙。
## Attempt 1 直接 blit Floor(2,8)/(3,9)/(1,10) 切到过渡块，观感花斑，已弃用。

const OUT_ATLAS := "res://assets/art/tiles/ruins_atlas.png"
const PROVEN_ATLAS := "res://assets/art/tiles/ruins_atlas16.png"
const OUT_TILESET := "res://data/tilesets/ruins.tres"
const CELL := 16
const TILE_PX := 32


func _init() -> void:
	var ok := _build()
	quit(0 if ok else 1)


func _build() -> bool:
	var atlas_img := _load_image(PROVEN_ATLAS)
	if atlas_img == null:
		push_error("missing proven atlas %s" % PROVEN_ATLAS)
		return false
	var err := atlas_img.save_png(ProjectSettings.globalize_path(OUT_ATLAS))
	if err != OK:
		push_error("save atlas failed %d" % err)
		return false
	print("ATLAS %s (from proven 16px strip)" % OUT_ATLAS)

	var texture := ImageTexture.create_from_image(atlas_img)
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(TILE_PX, TILE_PX)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, 1)
	tileset.set_physics_layer_collision_mask(0, 0)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = Vector2i(CELL, CELL)
	for x in 5:
		source.create_tile(Vector2i(x, 0))
	tileset.add_source(source, 0)
	for wall_x in [3, 4]:
		var data := source.get_tile_data(Vector2i(wall_x, 0), 0)
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([
			Vector2(0, 0),
			Vector2(TILE_PX, 0),
			Vector2(TILE_PX, TILE_PX),
			Vector2(0, TILE_PX),
		]))
	err = ResourceSaver.save(tileset, OUT_TILESET)
	if err != OK:
		push_error("save tileset failed %d" % err)
		return false
	print("TILESET %s" % OUT_TILESET)
	return true


func _load_image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	var err := image.load(ProjectSettings.globalize_path(path))
	if err != OK:
		push_error("load failed %s err=%d" % [path, err])
		return null
	return image
