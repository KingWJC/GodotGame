class_name EnemyArrow
extends Area2D

## 箭速和存活帧数文档没写，占位。墙（world 层1）阻挡。

var direction: Vector2 = Vector2.RIGHT
var speed: float = 240.0
var damage: float = 10.0
var frost_slow: bool = false
var _life: int = 90
var _spent: bool = false


func setup(dir: Vector2, dmg: float) -> void:
	direction = dir.normalized()
	damage = dmg
	rotation = direction.angle()


func set_frost(on: bool) -> void:
	frost_slow = on
	modulate = Color(0.65, 0.85, 1.15, 1.0) if on else Color.WHITE


func _ready() -> void:
	add_to_group("enemy_projectile")
	collision_layer = 256
	collision_mask = 8
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area)


func _physics_process(delta: float) -> void:
	var step := direction * speed * delta
	if _hits_world(global_position, global_position + step):
		queue_free()
		return
	global_position += step
	_life -= 1
	if _life <= 0:
		queue_free()


func _hits_world(from: Vector2, to: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	var q := PhysicsRayQueryParameters2D.create(from, to)
	q.collision_mask = 1 ## world
	q.exclude = [self]
	var hit := space.intersect_ray(q)
	return not hit.is_empty()


func _on_area(area: Area2D) -> void:
	if _spent:
		return
	var target := area.get_parent()
	if target == null or not target.has_method("receive_hit"):
		return
	_spent = true
	target.call("receive_hit", damage, 0.0, direction, self)
	if frost_slow or has_meta("frost_slow"):
		if target.has_method("apply_frost_slow"):
			target.call("apply_frost_slow", 90)
	set_deferred("monitoring", false)
	queue_free()
