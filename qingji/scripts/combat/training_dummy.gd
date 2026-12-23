class_name TrainingDummy
extends CharacterBody2D

## 木桩。不还手。闪白持续帧数走 FeelConfig。

@export var max_hp: float = 500.0

var hp: float = 500.0
var defense: float = 0.0
var hits: int = 0
var last_damage: float = 0.0
var burn_total_dealt: float = 0.0

var _burn_left: int = 0
var _burn_per_tick: float = 0.0
var _burn_elapsed: int = 0
var _base_color := Color(0.55, 0.55, 0.55, 1.0)

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	hp = max_hp
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	sprite.modulate = _base_color


func get_defense() -> float:
	return defense


func receive_hit(amount: float, knockback: float, from_dir: Vector2, is_crit: bool = false) -> void:
	hp -= amount
	hits += 1
	last_damage = amount
	HitFeel.on_enemy_hit(self, amount, false, is_crit)
	if knockback > 0.0 and from_dir.length_squared() > 0.0:
		velocity = from_dir.normalized() * knockback


## 灼烧：刷新至 duration 帧；每 60 帧跳一次 per_tick。不走 receive_hit。
func apply_burn(per_tick: float, duration_frames: int = 180) -> void:
	_burn_per_tick = per_tick
	_burn_left = duration_frames
	_burn_elapsed = 0


func _physics_process(delta: float) -> void:
	_tick_burn()
	if velocity.length_squared() > 1.0:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
	else:
		velocity = Vector2.ZERO


func _tick_burn() -> void:
	if _burn_left <= 0:
		return
	_burn_left -= 1
	_burn_elapsed += 1
	if _burn_elapsed % 60 != 0:
		return
	var dmg := _burn_per_tick
	if dmg <= 0.0:
		return
	hp -= dmg
	burn_total_dealt += dmg
	last_damage = dmg
	HitFeel.spawn_number_styled(self, dmg, &"burn")
	HitFeel.flash_sprite(self, Color(1.0, 0.55, 0.2, 1.0), 4)
