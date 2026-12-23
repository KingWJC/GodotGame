class_name BreakableProp
extends Node2D

## 可破坏物：子节点 Hurtbox 可被玩家 Hitbox 命中；不进 enemies 组、不计清房/击杀。
## Hurtbox 层 = enemy_hurtbox(5)=16，与敌人受击同层；不改碰撞层表。

enum Kind { POT, CRATE, PILLAR }

@export var kind: Kind = Kind.POT
@export var max_hp: float = 20.0

var hp: float = 20.0
var broken: bool = false
var last_drop: String = ""


func _ready() -> void:
	add_to_group("breakables")
	hp = max_hp
	_build_visual()
	var hurt := Area2D.new()
	hurt.name = "Hurtbox"
	hurt.collision_layer = 16
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.monitorable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0 if kind != Kind.PILLAR else 16.0
	shape.shape = circle
	hurt.add_child(shape)
	add_child(hurt)
	z_index = 2


func receive_hit(amount: float, _knockback: float = 0.0, _from_dir: Vector2 = Vector2.ZERO, _is_crit: bool = false) -> void:
	if broken:
		return
	hp -= amount
	HitFeel.flash_sprite(self, Color(1.2, 1.1, 0.8, 1.0), 4)
	if hp <= 0.0:
		_break_apart()


func _break_apart() -> void:
	if broken:
		return
	broken = true
	_drop_loot()
	preload("res://scripts/audio/audio_manager.gd").cue("pickup")
	var parent := get_parent()
	if parent != null:
		var Fx = preload("res://scripts/combat/skill_fx.gd")
		Fx.burst_path(parent, "res://assets/art/fx/skill_smoke_frames.tres", global_position, Vector2.DOWN, 1.2, false, Color(0.85, 0.75, 0.55, 0.9))
	queue_free()


func _drop_loot() -> void:
	## content RNG：1~3 徽记 或 5 HP（占位）。
	var rng: RandomNumberGenerator
	if Run.active and Run.has_method("content_rng"):
		rng = Run.content_rng()
	else:
		rng = RandomNumberGenerator.new()
		rng.seed = (int(Run.seed) if Run.active else 1) + 23 + hash(global_position)
	var roll := rng.randi_range(0, 1)
	if roll == 0:
		var amount := rng.randi_range(1, 3)
		last_drop = "sigil:%d" % amount
		if Run.active:
			Run.add_sigils(amount)
	else:
		last_drop = "heal:5"
		if Run.active and Run.has_method("heal_player"):
			Run.heal_player(5.0)


func _build_visual() -> void:
	var spr := Sprite2D.new()
	spr.name = "Sprite2D"
	spr.centered = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match kind:
		Kind.CRATE:
			spr.texture = load("res://assets/art/decor/crate.png") as Texture2D
			spr.scale = Vector2(2, 2)
		Kind.PILLAR:
			spr.texture = load("res://assets/art/tiles/pillar_block.png") as Texture2D
			spr.scale = Vector2(1.2, 1.6)
			spr.modulate = Color(0.75, 0.85, 1.0, 1.0)
			spr.position = Vector2(0, -10)
		_:
			spr.texture = load("res://assets/art/decor/pot.png") as Texture2D
			spr.scale = Vector2(2, 2)
	add_child(spr)
