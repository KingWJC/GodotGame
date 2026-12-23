extends Area2D

var direction: Vector2 = Vector2.RIGHT
var speed: float = 360.0
var damage: float = 50.0
var knockback: float = 0.0
var _life: int = 60
var _spent: bool = false
var _radius: float = 10.0
var _sprite: AnimatedSprite2D
var _trail: Line2D
var _trail_pts: PackedVector2Array = PackedVector2Array()


func setup(dir: Vector2, amount: float, knock: float = 0.0, radius: float = 10.0) -> void:
	direction = dir.normalized()
	damage = amount
	knockback = knock
	_radius = maxf(6.0, radius)
	rotation = direction.angle()


func _ready() -> void:
	collision_layer = 32
	collision_mask = 16
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = _radius
	shape.shape = circle
	add_child(shape)
	_trail = Line2D.new()
	_trail.width = 3.0
	_trail.default_color = Color(0.55, 1.0, 0.65, 0.55)
	_trail.z_index = 6
	_trail.top_level = true
	add_child(_trail)
	_sprite = AnimatedSprite2D.new()
	_sprite.z_index = 7
	_sprite.scale = Vector2(1.6, 1.6)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = load("res://assets/art/fx/skill_shot_frames.tres")
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("play"):
		_sprite.play("play")
	add_child(_sprite)
	area_entered.connect(_on_area)
	add_to_group("skill_fx")


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_trail_pts.append(global_position)
	if _trail_pts.size() > 8:
		_trail_pts.remove_at(0)
	if _trail != null:
		_trail.points = _trail_pts
	_sprite.scale = Vector2(1.6, 1.6) * (1.0 + 0.08 * sin(float(Time.get_ticks_msec()) * 0.02))
	_life -= 1
	if _life <= 0:
		queue_free()


func _on_area(area: Area2D) -> void:
	if _spent:
		return
	var target := area.get_parent()
	if target == null or target.is_in_group("player") or not target.has_method("receive_hit"):
		return
	_spent = true
	target.receive_hit(damage, knockback, direction)
	var parent := get_parent()
	if parent != null:
		var Fx = preload("res://scripts/combat/skill_fx.gd")
		Fx.burst_path(parent, "res://assets/art/fx/skill_spark_frames.tres", global_position, direction, 1.1, false)
		Fx.burst_path(parent, "res://assets/art/fx/skill_plant_frames.tres", global_position, direction, 1.2, true, Color(0.7, 1.0, 0.75))
	queue_free()
