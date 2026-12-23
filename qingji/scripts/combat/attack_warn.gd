extends Node2D

## 攻击预警纯表现：地面圈、瞄准线、蓄光点。不改帧数/判定。

var _ground: Polygon2D
var _extra_grounds: Array[Polygon2D] = []
var _aim: Line2D
var _glow: Sprite2D
var _shield: Polygon2D


func _ready() -> void:
	z_index = 6
	_ground = Polygon2D.new()
	_ground.name = "GroundWarn"
	_ground.visible = false
	_ground.z_index = -1
	add_child(_ground)
	_aim = Line2D.new()
	_aim.name = "AimLine"
	_aim.width = 1.5
	_aim.default_color = Color(1.0, 0.35, 0.25, 0.75)
	_aim.visible = false
	add_child(_aim)
	_glow = Sprite2D.new()
	_glow.name = "ChargeGlow"
	_glow.visible = false
	_glow.texture = _dot_tex()
	_glow.scale = Vector2(1.2, 1.2)
	_glow.modulate = Color(1.0, 0.7, 0.35, 0.7)
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_glow)
	_shield = Polygon2D.new()
	_shield.name = "ShieldGlow"
	_shield.visible = false
	_shield.color = Color(0.45, 0.75, 1.0, 0.35)
	_shield.polygon = PackedVector2Array([
		Vector2(6, -10), Vector2(14, -6), Vector2(14, 6), Vector2(6, 10), Vector2(4, 0),
	])
	add_child(_shield)


func clear_all() -> void:
	_ground.visible = false
	_ground.position = Vector2.ZERO
	for g in _extra_grounds:
		g.visible = false
	_aim.visible = false
	_glow.visible = false
	_shield.visible = false


func show_ground_ring(radius: float, tint: Color, pulse: float) -> void:
	_hide_extra_grounds()
	_ground.visible = true
	_ground.position = Vector2.ZERO
	_ground.color = Color(tint.r, tint.g, tint.b, 0.18 + 0.22 * pulse)
	_ground.polygon = _circle(radius, 20)


## 多落点预警：centers 为相对 Warn 节点（通常挂在敌人身上）的本地坐标。
func show_ground_rings(centers: Array, radius: float, tint: Color, pulse: float) -> void:
	if centers.is_empty():
		clear_all()
		return
	_paint_ring(_ground, centers[0] as Vector2, radius, tint, pulse)
	var need := centers.size() - 1
	while _extra_grounds.size() < need:
		var poly := Polygon2D.new()
		poly.name = "GroundWarnExtra%d" % _extra_grounds.size()
		poly.z_index = -1
		poly.visible = false
		add_child(poly)
		_extra_grounds.append(poly)
	for i in _extra_grounds.size():
		if i < need:
			_paint_ring(_extra_grounds[i], centers[i + 1] as Vector2, radius, tint, pulse)
		else:
			_extra_grounds[i].visible = false


func show_ground_ring_at(local_pos: Vector2, radius: float, tint: Color, pulse: float) -> void:
	## 兼容单点调用；多落点请用 show_ground_rings。
	show_ground_rings([local_pos], radius, tint, pulse)


func _paint_ring(poly: Polygon2D, local_pos: Vector2, radius: float, tint: Color, pulse: float) -> void:
	poly.visible = true
	poly.position = local_pos
	poly.color = Color(tint.r, tint.g, tint.b, 0.18 + 0.22 * pulse)
	poly.polygon = _circle(radius, 20)


func _hide_extra_grounds() -> void:
	for g in _extra_grounds:
		g.visible = false


func show_aim_line(origin: Vector2, direction: Vector2, length: float) -> void:
	_aim.visible = true
	var dir := direction.normalized()
	_aim.clear_points()
	_aim.add_point(origin)
	_aim.add_point(origin + dir * length)
	var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.025)
	_aim.default_color = Color(1.0, 0.4, 0.28, pulse)


func show_charge_glow(at: Vector2, tint: Color) -> void:
	_glow.visible = true
	_glow.position = at
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.03)
	_glow.modulate = Color(tint.r, tint.g, tint.b, 0.45 + 0.4 * pulse)
	_glow.scale = Vector2(1.0 + pulse * 0.35, 1.0 + pulse * 0.35)


func show_shield(facing: Vector2, on: bool) -> void:
	_shield.visible = on
	if not on:
		return
	_shield.rotation = facing.angle()
	var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.02)
	_shield.color = Color(0.45, 0.78, 1.0, 0.25 + 0.25 * pulse)


static func _circle(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _dot_tex() -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var c := Vector2(7.5, 7.5)
	for y in 16:
		for x in 16:
			var d := Vector2(float(x), float(y)).distance_to(c) / 8.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(image)
