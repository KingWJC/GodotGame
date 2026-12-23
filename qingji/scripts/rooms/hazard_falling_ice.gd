extends Node2D

## 落冰机关：预警圈约 0.35s（21 帧）后砸下，可翻滚开。

const WARN_FRAMES := 21
const ACTIVE_FRAMES := 12
const COOLDOWN_FRAMES := 180

var damage: float = 18.0
var radius_px: float = 28.0
var _phase: String = "idle"
var _left: int = 0
var _hit: bool = false
var _warn_ring: Polygon2D
var _ice_spr: Sprite2D
var _hit_area: Area2D


func force_warn() -> void:
	_phase = "warn"
	_left = WARN_FRAMES
	_hit = false


func _ready() -> void:
	_warn_ring = Polygon2D.new()
	_warn_ring.name = "WarnRing"
	_warn_ring.color = Color(0.55, 0.85, 1.0, 0.0)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a), sin(a)) * radius_px)
	_warn_ring.polygon = pts
	add_child(_warn_ring)
	_ice_spr = Sprite2D.new()
	_ice_spr.texture = load("res://assets/art/props/scroll_ice.png") as Texture2D
	_ice_spr.centered = true
	_ice_spr.visible = false
	_ice_spr.modulate = Color(0.7, 0.9, 1.2, 0.95)
	_ice_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_ice_spr)
	_hit_area = Area2D.new()
	_hit_area.collision_layer = 512
	_hit_area.collision_mask = 8
	_hit_area.monitoring = false
	_hit_area.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius_px
	shape.shape = circle
	_hit_area.add_child(shape)
	_hit_area.area_entered.connect(_on_area)
	add_child(_hit_area)
	_phase = "cooldown"
	_left = 30 + (hash(global_position) % 90)


func _physics_process(_delta: float) -> void:
	_left -= 1
	match _phase:
		"idle", "cooldown":
			_warn_ring.color.a = 0.0
			_ice_spr.visible = false
			_hit_area.monitoring = false
			if _left <= 0:
				_phase = "warn"
				_left = WARN_FRAMES
				_hit = false
				preload("res://scripts/audio/audio_manager.gd").cue("warn")
		"warn":
			var pulse := 0.35 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.04)
			_warn_ring.color = Color(0.55, 0.85, 1.0, pulse)
			if _left <= 0:
				_phase = "active"
				_left = ACTIVE_FRAMES
				_ice_spr.visible = true
				_ice_spr.position = Vector2(0, -40)
				_hit_area.monitoring = true
				var Fx = preload("res://scripts/combat/skill_fx.gd")
				Fx.shake(0.2)
		"active":
			_warn_ring.color.a = 0.15
			_ice_spr.position = _ice_spr.position.move_toward(Vector2.ZERO, 8.0)
			if _left <= 0:
				_phase = "cooldown"
				_left = COOLDOWN_FRAMES
				_hit_area.monitoring = false
				_ice_spr.visible = false


func _on_area(area: Area2D) -> void:
	if _hit or _phase != "active":
		return
	var t := area.get_parent()
	if t == null or not t.has_method("receive_hit"):
		return
	if not (t.is_in_group("player") or t.is_in_group("run_player")):
		return
	_hit = true
	t.call("receive_hit", damage, 20.0, Vector2.DOWN)
	if t.has_method("apply_frost_slow"):
		t.call("apply_frost_slow", 60)
