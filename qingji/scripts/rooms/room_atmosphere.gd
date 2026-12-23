extends RefCounted

## H2 氛围：只在预制锚点 D/L/F 成组摆放；光照/遮挡从墙/柱/L 派生。
## 禁止旧版 hash 散点石头叶子 + 固定比例道具点。


static func apply(room: Node2D, room_id: String = "") -> void:
	if room == null:
		return
	var cfg := _config()
	var id := room_id
	if id == "" and room.has_method("get") and room.get("def_path") != null:
		var def := load(str(room.def_path)) as RoomDef
		if def != null:
			id = def.id
	if id == "" and room.get("room_def") is RoomDef:
		id = (room.room_def as RoomDef).id
	if id == "":
		id = "room_arena"
	var theme: Dictionary = preload("res://scripts/rooms/room_theme.gd").for_id(id)
	var size := _room_size(room)
	_ensure_layers(room)
	_apply_modulate(room, theme)
	_build_parallax(room, size, theme)
	_clear_host(room, "Details") ## 细节地面由 TileMap `,` / 噪声负责，不再撒 sprite
	_build_props_from_anchors(room, theme, id)
	_build_foreground_from_anchors(room, theme)
	_build_lighting(room, size, theme, cfg, id)
	_build_ambient_fx(room, size, theme, cfg, id)
	_build_room_frame(room, size, theme)
	_style_boss_doors(room, id)


static func _config() -> VisualConfig:
	var loaded := load("res://data/config/visual.tres")
	if loaded is VisualConfig:
		return loaded as VisualConfig
	return VisualConfig.new()


static func _ensure_layers(room: Node2D) -> void:
	for layer_name: String in ["ParallaxBg", "Details", "Props", "Foreground", "Lighting", "Ambient"]:
		if room.get_node_or_null(layer_name) != null:
			continue
		var node := Node2D.new()
		node.name = layer_name
		room.add_child(node)
	var props := room.get_node("Props") as Node2D
	props.y_sort_enabled = true
	props.z_index = 1
	var details := room.get_node("Details") as Node2D
	details.z_index = 0
	var fg := room.get_node("Foreground") as Node2D
	fg.z_index = 20
	fg.modulate = Color(1, 1, 1, 0.55)
	var lighting := room.get_node("Lighting") as Node2D
	lighting.z_index = 5
	var bg := room.get_node("ParallaxBg")
	room.move_child(bg, 0)


static func _apply_modulate(room: Node2D, theme: Dictionary) -> void:
	var node := room.get_node_or_null("CanvasModulate") as CanvasModulate
	if node == null:
		node = CanvasModulate.new()
		node.name = "CanvasModulate"
		room.add_child(node)
	node.color = theme.get("modulate", Color(0.72, 0.78, 0.92, 1.0)) as Color


static func _build_parallax(room: Node2D, size: Vector2, theme: Dictionary) -> void:
	var host := room.get_node("ParallaxBg") as Node2D
	_free_children(host)
	var pad := 160.0
	var fog_col: Color = theme.get("fog", Color(0.5, 0.55, 0.65, 0.16)) as Color
	var wash := Sprite2D.new()
	wash.name = "FarWash"
	wash.centered = false
	wash.position = Vector2(-pad, -pad)
	wash.texture = _solid_tex(Color(fog_col.r * 0.4, fog_col.g * 0.42, fog_col.b * 0.5, 1.0))
	wash.scale = (size + Vector2(pad * 2.0, pad * 2.0)) / 16.0
	wash.z_index = -20
	host.add_child(wash)
	var fog_tex := load("res://assets/art/fx/env/fog.png") as Texture2D
	if fog_tex != null:
		var fog := Sprite2D.new()
		fog.name = "Fog"
		fog.texture = fog_tex
		fog.centered = true
		fog.position = size * 0.5
		fog.modulate = fog_col
		fog.scale = Vector2(size.x / maxf(fog_tex.get_width(), 1.0), size.y / maxf(fog_tex.get_height(), 1.0)) * 1.2
		fog.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fog.z_index = -10
		host.add_child(fog)
	var ray_tex := load("res://assets/art/fx/env/raylight.png") as Texture2D
	if ray_tex != null:
		var ray := Sprite2D.new()
		ray.name = "Raylight"
		ray.texture = ray_tex
		ray.centered = true
		ray.position = Vector2(size.x * 0.55, size.y * 0.2)
		ray.modulate = Color(1, 1, 1, 0.12)
		ray.scale = Vector2(2.5, 2.0)
		ray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ray.z_index = -5
		host.add_child(ray)


static func _build_props_from_anchors(room: Node2D, theme: Dictionary, room_id: String) -> void:
	var host := room.get_node("Props") as Node2D
	_free_children(host)
	var ThemeScript = preload("res://scripts/rooms/room_theme.gd")
	var keys: Array = theme.get("props", ["crate", "pot"]) as Array
	var anchors: Array = room.get_meta("anchor_props", []) as Array
	var pillars: Array = room.get_meta("anchor_pillars", []) as Array
	## 柱：Y-sort 遮挡用视觉块（碰撞已在 Walls P 格）
	var pillar_tex := load("res://assets/art/tiles/pillar_block.png") as Texture2D
	for i in pillars.size():
		var at: Vector2 = pillars[i]
		if pillar_tex == null:
			break
		var spr := Sprite2D.new()
		spr.name = "PillarVis_%d" % i
		spr.texture = pillar_tex
		spr.centered = true
		spr.position = at + Vector2(0, -8)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.z_index = 2
		host.add_child(spr)
	## 道具簇：每个 D 锚点成组（主件 + 碎件）
	for i in anchors.size():
		var at: Vector2 = anchors[i]
		var key := str(keys[i % keys.size()])
		_place_prop_cluster(host, ThemeScript, key, at, i)
	## 内容房水洼：仅 fountain/elite/boss，放在房中心附近且不随机散
	if room_id == "room_fountain" or room_id == "room_elite" or room_id == "room_boss":
		var puddle := Sprite2D.new()
		puddle.name = "Puddle"
		puddle.texture = load("res://assets/art/props/water.png") as Texture2D
		puddle.centered = true
		var size := _room_size(room)
		puddle.position = Vector2(size.x * 0.48, size.y * 0.55)
		puddle.scale = Vector2(2.5, 1.6)
		puddle.modulate = Color(0.7, 0.85, 1.0, 0.45) if room_id != "room_fountain" else Color(1, 1, 1, 0.7)
		puddle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		host.add_child(puddle)


static func _place_prop_cluster(host: Node2D, ThemeScript: GDScript, key: String, at: Vector2, index: int) -> void:
	var path: String = ThemeScript.prop_path(key)
	var tex := load(path) as Texture2D
	if tex == null:
		return
	var spr := Sprite2D.new()
	spr.name = "Prop_%s_%d" % [key, index]
	spr.texture = tex
	spr.centered = true
	spr.position = at
	if key == "flower" and tex.get_width() >= 16:
		var atx := AtlasTexture.new()
		atx.atlas = tex
		atx.region = Rect2(0, 0, 16, 16)
		spr.texture = atx
	## 宝箱装饰略放大，与可交互宝箱观感一致
	var sc := 2.8 if key == "chest" else 2.0
	spr.scale = Vector2(sc, sc)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(spr)
	if key in ["crate", "chest", "pot"]:
		_add_prop_body(spr, 12.0 if key == "chest" else 10.0)
	## 簇伴：碎砖/小罐偏移
	var side_key := "skull" if key != "skull" else "pot"
	var side_path: String = ThemeScript.prop_path(side_key)
	var side_tex := load(side_path) as Texture2D
	if side_tex != null:
		var side := Sprite2D.new()
		side.name = "PropSide_%d" % index
		side.texture = side_tex
		side.centered = true
		side.position = at + Vector2(14, 6)
		side.scale = Vector2(2, 2)
		side.modulate = Color(1, 1, 1, 0.9)
		side.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		host.add_child(side)


static func _build_foreground_from_anchors(room: Node2D, _theme: Dictionary) -> void:
	var host := room.get_node("Foreground") as Node2D
	_free_children(host)
	var anchors: Array = room.get_meta("anchor_fg", []) as Array
	var leaf := load("res://assets/art/fx/ambient/leaf.png") as Texture2D
	if leaf == null:
		return
	for i in anchors.size():
		var at: Vector2 = anchors[i]
		var spr := Sprite2D.new()
		spr.texture = leaf
		spr.centered = true
		spr.position = Vector2(at.x, mini(at.y, 28.0))
		spr.scale = Vector2(2.5, 2.5)
		spr.modulate = Color(1, 1, 1, 0.4)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		host.add_child(spr)


static func _add_prop_body(spr: Sprite2D, radius: float) -> void:
	var body := StaticBody2D.new()
	body.name = "Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	body.add_child(shape)
	spr.add_child(body)


static func _build_lighting(room: Node2D, size: Vector2, theme: Dictionary, cfg: VisualConfig, room_id: String) -> void:
	var host := room.get_node("Lighting") as Node2D
	_free_children(host)
	var lights: Array[PointLight2D] = []
	var tex := _soft_light_tex()
	var light_anchors: Array = room.get_meta("anchor_lights", []) as Array
	if bool(theme.get("torch", true)):
		var spots: Array = light_anchors
		if spots.is_empty():
			spots = [Vector2(size.x * 0.2, size.y * 0.28), Vector2(size.x * 0.8, size.y * 0.28)]
		for i in spots.size():
			if lights.size() >= cfg.max_point_lights - 1:
				break
			var at: Vector2 = spots[i]
			lights.append(_make_light(host, "Torch%d" % i, at, cfg.torch_color, cfg.torch_energy, cfg.torch_radius, tex, true))
	if bool(theme.get("cool", false)) or bool(theme.get("frost", false)):
		var col := cfg.cool_light_color
		var energy := cfg.cool_light_energy
		if bool(theme.get("frost", false)):
			col = Color(0.55, 0.75, 1.0, 1.0)
			energy = 0.7
		lights.append(_make_light(host, "CoolCenter", Vector2(size.x * 0.5, size.y * 0.55), col, energy, cfg.cool_light_radius, tex, false))
		if room_id == "room_boss" or room_id == "room_elite":
			lights.append(_make_light(host, "CoolSide", Vector2(size.x * 0.28, size.y * 0.35), col, energy * 0.75, cfg.cool_light_radius * 0.85, tex, false))

	_build_occluders(room, size, cfg)
	var ambient := room.get_node_or_null("Ambient") as Node2D
	_free_children(ambient)
	var ctrl := preload("res://scripts/rooms/room_ambient.gd").new()
	ambient.add_child(ctrl)
	var fog := room.get_node_or_null("ParallaxBg/Fog") as Sprite2D
	var modulate := room.get_node_or_null("CanvasModulate") as CanvasModulate
	ctrl.setup(room_id, cfg, modulate, fog)
	for light in lights:
		if str(light.name).begins_with("Torch"):
			ctrl.register_torch(light, light.energy)


static func _make_light(host: Node2D, light_name: String, at: Vector2, color: Color, energy: float, radius: float, tex: Texture2D, shadows: bool) -> PointLight2D:
	var light := PointLight2D.new()
	light.name = light_name
	light.position = at
	light.color = color
	light.energy = energy
	light.texture = tex
	light.texture_scale = maxf(0.2, radius / 64.0)
	light.shadow_enabled = shadows
	light.shadow_filter = Light2D.SHADOW_FILTER_NONE
	host.add_child(light)
	return light


static func _build_occluders(room: Node2D, size: Vector2, cfg: VisualConfig) -> void:
	var host := room.get_node("Lighting") as Node2D
	var existing := 0
	## 四边薄 occluder
	var edges: Array[Rect2] = [
		Rect2(0, 0, size.x, 24),
		Rect2(0, size.y - 24, size.x, 24),
		Rect2(0, 0, 24, size.y),
		Rect2(size.x - 24, 0, 24, size.y),
	]
	for i in edges.size():
		if existing >= cfg.max_occluders:
			break
		var oc := LightOccluder2D.new()
		oc.name = "WallOcc%d" % i
		var poly := OccluderPolygon2D.new()
		var r: Rect2 = edges[i]
		poly.polygon = PackedVector2Array([
			r.position,
			r.position + Vector2(r.size.x, 0),
			r.position + r.size,
			r.position + Vector2(0, r.size.y),
		])
		oc.occluder = poly
		host.add_child(oc)
		existing += 1
	## 柱 / 内墙：读 Walls 实心格（抽样，预算内）
	var walls := room.get_node_or_null("Walls") as TileMapLayer
	if walls == null:
		return
	var w := int(size.x / 32.0)
	var h := int(size.y / 32.0)
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if existing >= cfg.max_occluders:
				return
			if walls.get_cell_source_id(Vector2i(x, y)) == -1:
				continue
			var atlas := walls.get_cell_atlas_coords(Vector2i(x, y))
			## 跳过门砖
			if atlas == Vector2i(0, 2):
				continue
			## 跳过真正边框外圈
			if x <= 1 or y <= 1 or x >= w - 2 or y >= h - 2:
				continue
			var oc2 := LightOccluder2D.new()
			oc2.name = "PillarOcc_%d_%d" % [x, y]
			oc2.position = Vector2(x * 32, y * 32)
			var poly2 := OccluderPolygon2D.new()
			poly2.polygon = PackedVector2Array([
				Vector2(4, 4), Vector2(28, 4), Vector2(28, 28), Vector2(4, 28),
			])
			oc2.occluder = poly2
			host.add_child(oc2)
			existing += 1


static func _build_ambient_fx(room: Node2D, size: Vector2, theme: Dictionary, cfg: VisualConfig, _room_id: String) -> void:
	var ambient := room.get_node("Ambient") as Node2D
	## Ambient 可能已有 ambient ctrl；粒子另加
	var kind := str(theme.get("particle", "leaf"))
	var tex_path := "res://assets/art/fx/ambient/leaf.png"
	match kind:
		"snow":
			tex_path = "res://assets/art/fx/ambient/snow.png"
		"ember", "spark":
			tex_path = "res://assets/art/fx/ambient/spark.png"
		"fire":
			tex_path = "res://assets/art/fx/ambient/fire.png"
	var tex := load(tex_path) as Texture2D
	var particles := CPUParticles2D.new()
	particles.name = "Weather"
	particles.amount = cfg.particle_amount
	particles.lifetime = 3.5
	particles.preprocess = 1.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(size.x * 0.45, 8.0)
	particles.position = Vector2(size.x * 0.5, 12.0)
	particles.direction = Vector2(0.15, 1.0)
	particles.spread = 18.0
	particles.gravity = Vector2(0, 18)
	particles.initial_velocity_min = 12.0
	particles.initial_velocity_max = 28.0
	particles.scale_amount_min = 0.8
	particles.scale_amount_max = 1.4
	particles.texture = tex
	particles.z_index = 8
	if kind == "snow" or bool(theme.get("frost", false)):
		particles.color = Color(0.85, 0.92, 1.0, 0.75)
		particles.gravity = Vector2(0, 10)
	elif kind == "ember" or kind == "spark":
		particles.color = Color(1.0, 0.7, 0.35, 0.7)
		particles.gravity = Vector2(0, -8)
		particles.direction = Vector2(0, -1)
		particles.position = Vector2(size.x * 0.5, size.y * 0.7)
	ambient.add_child(particles)
	var mist := Sprite2D.new()
	mist.name = "GroundMist"
	var fog_tex := load("res://assets/art/fx/env/fog.png") as Texture2D
	mist.texture = fog_tex
	mist.centered = true
	mist.position = Vector2(size.x * 0.5, size.y * 0.75)
	mist.modulate = Color(1, 1, 1, cfg.fog_alpha * 0.6)
	if fog_tex != null:
		mist.scale = Vector2(size.x / float(fog_tex.get_width()) * 0.9, 0.45)
	mist.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mist.z_index = 2
	ambient.add_child(mist)


static func _build_room_frame(room: Node2D, size: Vector2, theme: Dictionary) -> void:
	## 商业可读性：四边柔暗框 + 内金线，压住画面边缘、突出可走区（不挡碰撞）。
	var host := room.get_node_or_null("Ambient") as Node2D
	if host == null:
		return
	var old := host.get_node_or_null("RoomFrame")
	if old != null:
		old.queue_free()
	var frame := Node2D.new()
	frame.name = "RoomFrame"
	frame.z_index = 30
	host.add_child(frame)
	var frost := bool(theme.get("frost", false)) or bool(theme.get("cool", false))
	var edge := Color(0.02, 0.03, 0.06, 0.55) if frost else Color(0.04, 0.02, 0.03, 0.52)
	var accent := Color(0.55, 0.72, 0.95, 0.35) if frost else Color(0.78, 0.58, 0.28, 0.38)
	var thick := 18.0
	## 四边暗带
	_add_frame_poly(frame, "EdgeT", PackedVector2Array([
		Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, thick), Vector2(0, thick),
	]), edge)
	_add_frame_poly(frame, "EdgeB", PackedVector2Array([
		Vector2(0, size.y - thick), Vector2(size.x, size.y - thick), Vector2(size.x, size.y), Vector2(0, size.y),
	]), edge)
	_add_frame_poly(frame, "EdgeL", PackedVector2Array([
		Vector2(0, 0), Vector2(thick, 0), Vector2(thick, size.y), Vector2(0, size.y),
	]), edge)
	_add_frame_poly(frame, "EdgeR", PackedVector2Array([
		Vector2(size.x - thick, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x - thick, size.y),
	]), edge)
	## 内描边（1px 视觉）
	var inset := thick - 2.0
	_add_frame_poly(frame, "LineT", PackedVector2Array([
		Vector2(inset, inset), Vector2(size.x - inset, inset),
		Vector2(size.x - inset, inset + 1.5), Vector2(inset, inset + 1.5),
	]), accent)
	_add_frame_poly(frame, "LineB", PackedVector2Array([
		Vector2(inset, size.y - inset - 1.5), Vector2(size.x - inset, size.y - inset - 1.5),
		Vector2(size.x - inset, size.y - inset), Vector2(inset, size.y - inset),
	]), accent)


static func _add_frame_poly(parent: Node2D, poly_name: String, pts: PackedVector2Array, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.name = poly_name
	poly.polygon = pts
	poly.color = color
	parent.add_child(poly)


static func _style_boss_doors(room: Node2D, room_id: String) -> void:
	if room_id != "room_boss":
		return
	_restyle_door(room.get_node_or_null("EntranceLock"), "res://assets/art/props/scroll_ice.png", Color(0.55, 0.7, 1.0, 1.0))
	_restyle_door(room.get_node_or_null("ExitDoor"), "res://assets/art/props/scroll_fire.png", Color(0.95, 0.75, 0.4, 1.0))


static func _restyle_door(door: Node, tex_path: String, tint: Color) -> void:
	if door == null:
		return
	var spr := door.get_node_or_null("Sprite2D") as Sprite2D
	if spr == null:
		return
	var tex := load(tex_path) as Texture2D
	if tex != null:
		spr.texture = tex
	spr.modulate = tint
	spr.scale = Vector2(2.5, 3.5)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func _clear_host(room: Node2D, host_name: String) -> void:
	var host := room.get_node_or_null(host_name) as Node2D
	if host != null:
		_free_children(host)


static func _free_children(node: Node) -> void:
	if node == null:
		return
	for c in node.get_children():
		c.queue_free()


static func _room_size(room: Node2D) -> Vector2:
	var camera := room.get_node_or_null("Camera2D") as Camera2D
	if camera != null and camera.limit_right > 0 and camera.limit_bottom > 0:
		return Vector2(float(camera.limit_right), float(camera.limit_bottom))
	if room.get("room_def") is RoomDef:
		var ps: Vector2i = (room.room_def as RoomDef).pixel_size()
		return Vector2(ps)
	return Vector2(1280, 768)


static func _soft_light_tex() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(31.5, 31.5)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x), float(y)).distance_to(center) / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			image.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)


static func _solid_tex(color: Color) -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)
