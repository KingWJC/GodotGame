extends AnimatedSprite2D

const SlashCatalog = preload("res://scripts/combat/slash_catalog.gd")

@onready var _body: PlayerController = get_parent() as PlayerController

var _swing: AnimatedSprite2D
var _swing_token := -1
var _charge_aura: Sprite2D
var _charge_ring: Polygon2D


func _ready() -> void:
	offset = Vector2(0, -4)
	_ensure_shadow()
	_swing = (load("res://scripts/combat/swing_fx.gd") as GDScript).new() as AnimatedSprite2D
	_swing.name = "SwingFx"
	_body.add_child.call_deferred(_swing)
	_ensure_charge_fx()


func _ensure_shadow() -> void:
	if _body.get_node_or_null("FootShadow") != null:
		return
	var cfg := load("res://data/config/visual.tres") as Resource
	var shadow := Polygon2D.new()
	shadow.name = "FootShadow"
	shadow.z_index = -1
	shadow.polygon = PackedVector2Array([
		Vector2(-10, -4), Vector2(10, -4), Vector2(8, 4), Vector2(-8, 4),
	])
	if cfg != null and cfg.get("shadow_scale") != null:
		shadow.scale = cfg.shadow_scale
		shadow.modulate = cfg.shadow_modulate
		shadow.position = cfg.shadow_offset
	else:
		shadow.scale = Vector2(1.1, 0.35)
		shadow.modulate = Color(0, 0, 0, 0.35)
		shadow.position = Vector2(0, 10)
	_body.add_child.call_deferred(shadow)


func _ensure_charge_fx() -> void:
	_charge_aura = Sprite2D.new()
	_charge_aura.name = "ChargeAura"
	_charge_aura.visible = false
	_charge_aura.z_index = 3
	_charge_aura.centered = true
	_charge_aura.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path := "res://assets/art/fx/boon/charge_aura.png"
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(0, 0, mini(25, tex.get_width()), tex.get_height())
			_charge_aura.texture = atlas
	_body.add_child.call_deferred(_charge_aura)
	_charge_ring = Polygon2D.new()
	_charge_ring.name = "ChargeRing"
	_charge_ring.visible = false
	_charge_ring.z_index = 2
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(Vector2(cos(a), sin(a)) * 18.0)
	_charge_ring.polygon = pts
	_charge_ring.color = Color(1.0, 0.75, 0.35, 0.35)
	_body.add_child.call_deferred(_charge_ring)


func _process(_delta: float) -> void:
	if _body == null or sprite_frames == null:
		return
	var anim := _animation_name()
	if sprite_frames.has_animation(anim):
		if animation != anim or not is_playing():
			play(anim)
	flip_h = anim == "dead" and _body.facing.x < 0.0
	_sync_swing()
	_sync_charge()


func _animation_name() -> String:
	if _body.hp <= 0.0:
		return "dead"
	var dir := _dir_name()
	if _body.is_dashing():
		var dash_anim := "dash_%s" % dir
		if sprite_frames.has_animation(dash_anim):
			return dash_anim
		return "dash"
	if _body.is_attacking() or _body.is_charging_heavy():
		return "attack_%s" % dir
	if _body.velocity.length() > 1.0:
		return "walk_%s" % dir
	return "idle_%s" % dir


func _dir_name() -> String:
	var facing := _body.facing
	if absf(facing.x) > absf(facing.y):
		return "left" if facing.x < 0.0 else "right"
	return "down" if facing.y > 0.0 else "up"


func _sync_swing() -> void:
	if _swing == null:
		return
	if not _body.is_attacking():
		_swing_token = -1
		return
	if _body.attack_combo_index == _swing_token:
		return
	_force_swing(_body.attack_combo_index)


func _force_swing(combo_index: int) -> void:
	if _swing == null:
		return
	_swing_token = combo_index
	var feel := HitFeel.config()
	var scale_v := feel.slash_scale_1
	var tint := Color(1.0, 1.0, 0.92, 1.0)
	var bright := 1.0
	var dist := 20.0
	match combo_index:
		1:
			scale_v = feel.slash_scale_2
			bright = 1.15
			tint = Color(1.0, 0.9, 0.55, 1.0)
			dist = 24.0
		2:
			scale_v = feel.slash_scale_3
			bright = 1.35
			tint = Color(1.0, 0.65, 0.4, 1.0)
			dist = 28.0
		99:
			scale_v = feel.slash_scale_3 * 1.15
			bright = 1.4
			tint = Color(1.0, 0.85, 0.5, 1.0)
			dist = 26.0
		100:
			scale_v = feel.slash_scale_3 * 1.25
			bright = 1.45
			tint = Color(0.75, 0.9, 1.0, 1.0)
			dist = 30.0
		_:
			scale_v = feel.slash_scale_1
	_swing.modulate = Color(tint.r * bright, tint.g * bright, tint.b * bright, 1.0)
	var frames := SlashCatalog.frames_for_combo(combo_index)
	_swing.arm(frames, _body.facing, dist, scale_v)


func _sync_charge() -> void:
	var charging := _body.is_charging_heavy()
	if _charge_aura != null:
		_charge_aura.visible = charging
		if charging:
			var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.012)
			_charge_aura.modulate = Color(1.0, 0.8, 0.4, pulse)
			_charge_aura.rotation += 0.08
			_charge_aura.scale = Vector2(1.2 + pulse * 0.4, 1.2 + pulse * 0.4)
	if _charge_ring != null:
		_charge_ring.visible = charging
		if charging:
			var t := float(Time.get_ticks_msec()) * 0.01
			var a := 0.25 + 0.35 * sin(t)
			_charge_ring.color = Color(1.0, 0.72, 0.3, a)
			_charge_ring.scale = Vector2.ONE * (1.0 + 0.15 * sin(t * 1.3))
