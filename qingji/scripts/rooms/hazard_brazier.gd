class_name HazardBrazier
extends Node2D

## 火盆喷射：周期预警后喷火。hazard 层打 player_hurtbox；不误伤敌人（mask 仅 8）。

const WARN_FRAMES := 36
const ACTIVE_FRAMES := 18
const COOL_FRAMES := 120
const DAMAGE := 12.0 ## 占位

var _phase: String = "cool"
var _left: int = 30
var _hitbox: Area2D
var _warn: Node2D
var _sprayed: bool = false


func _ready() -> void:
	add_to_group("hazards")
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	spr.texture = load("res://assets/art/props/scroll_fire.png") as Texture2D
	spr.centered = true
	spr.scale = Vector2(2.2, 2.2)
	spr.modulate = Color(1.0, 0.55, 0.25, 1.0)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	_warn = (load("res://scripts/combat/attack_warn.gd") as GDScript).new() as Node2D
	_warn.name = "AttackWarn"
	add_child(_warn)
	_hitbox = Area2D.new()
	_hitbox.name = "Spray"
	_hitbox.collision_layer = 512 ## hazard
	_hitbox.collision_mask = 8 ## player_hurtbox only
	_hitbox.monitoring = false
	_hitbox.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 40.0
	shape.shape = circle
	_hitbox.add_child(shape)
	add_child(_hitbox)
	_hitbox.area_entered.connect(_on_area)
	## 错开相位，避免同帧全喷（用位置哈希，不耗玩法 RNG）。
	_left = 20 + int(abs(hash(global_position))) % 90


func _physics_process(_delta: float) -> void:
	_left -= 1
	match _phase:
		"cool":
			_warn.call("clear_all")
			if _left <= 0:
				_phase = "warn"
				_left = WARN_FRAMES
		"warn":
			var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)
			_warn.call("show_ground_ring", 40.0, Color(1.0, 0.4, 0.15, 1.0), pulse)
			_warn.call("show_charge_glow", Vector2(0, -8), Color(1.0, 0.5, 0.2, 1.0))
			if _left <= 0:
				_phase = "active"
				_left = ACTIVE_FRAMES
				_sprayed = false
				_hitbox.monitoring = true
		"active":
			_warn.call("show_ground_ring", 40.0, Color(1.0, 0.25, 0.1, 1.0), 1.0)
			if _left <= 0:
				_hitbox.monitoring = false
				_phase = "cool"
				_left = COOL_FRAMES
				_warn.call("clear_all")


func _on_area(area: Area2D) -> void:
	if _phase != "active" or _sprayed:
		return
	var target := area.get_parent()
	if target == null or not target.has_method("receive_hit"):
		return
	## 只打玩家组
	if not (target.is_in_group("player") or target.is_in_group("run_player")):
		return
	_sprayed = true
	target.call("receive_hit", DAMAGE, 10.0, Vector2.UP)
