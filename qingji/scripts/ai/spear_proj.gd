extends Area2D

## 投矛民兵投射物。层 projectile(9)=256，打 player_hurtbox(4)=8；墙阻挡。

var direction: Vector2 = Vector2.RIGHT
var speed: float = 280.0
var damage: float = 14.0
var _life: int = 100
var _spent: bool = false


func setup(dir: Vector2, dmg: float) -> void:
	direction = dir.normalized()
	damage = dmg
	rotation = direction.angle()


func _ready() -> void:
	add_to_group("enemy_projectile")
	collision_layer = 256
	collision_mask = 8
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 6)
	shape.shape = rect
	add_child(shape)
	var spr := Sprite2D.new()
	spr.name = "Sprite"
	spr.texture = load("res://assets/art/fx/skill_plant_spike.png") as Texture2D
	if spr.texture == null:
		spr.texture = load("res://assets/art/props/scroll_fire.png") as Texture2D
	spr.centered = true
	spr.scale = Vector2(1.4, 0.7)
	spr.modulate = Color(0.95, 0.8, 0.45, 1.0)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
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
	q.collision_mask = 1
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
	target.call("receive_hit", damage, 20.0, direction)
	set_deferred("monitoring", false)
	queue_free()
