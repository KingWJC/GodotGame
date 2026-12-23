extends Area2D

var _attack: AttackDef
var _shape: RectangleShape2D
var _hit_ids: Dictionary = {}


func _ready() -> void:
	collision_layer = 64
	collision_mask = 8
	monitoring = false
	monitorable = false
	_shape = RectangleShape2D.new()
	_shape.size = Vector2(8, 8)
	$CollisionShape2D.shape = _shape
	area_entered.connect(_try_hit)


func begin_swing(attack: AttackDef) -> void:
	_attack = attack
	_hit_ids.clear()
	_shape.size = attack.hitbox_size
	set_window_active(false)
	place()


func set_window_active(active: bool) -> void:
	set_deferred("monitoring", active)


func place() -> void:
	var body := get_parent() as Node2D
	if body == null or _attack == null:
		return
	var facing: Vector2 = body.get("facing")
	var reach := 12.0 + _attack.hitbox_size.x * 0.5
	position = facing * reach
	rotation = facing.angle()


func poll_hits() -> void:
	if not monitoring or _attack == null:
		return
	for area: Area2D in get_overlapping_areas():
		_try_hit(area)


func _try_hit(area: Area2D) -> void:
	if _attack == null or not monitoring:
		return
	var id := area.get_instance_id()
	if _hit_ids.has(id):
		return
	var target := area.get_parent()
	if target == null or target == get_parent() or not target.has_method("receive_hit"):
		return
	_hit_ids[id] = true
	var body := get_parent()
	var amount := float(body.get("strike_damage"))
	var facing: Vector2 = body.get("facing")
	## 第 4 参传入攻击者，供护盾反弹；旧三参签名仍兼容。
	target.call("receive_hit", amount, _attack.knockback, facing, body)
	body.set("local_hitstop", _attack.hitstop_frames())
