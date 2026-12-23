extends Area2D

## 二阶段地刺留下的冰面。3 秒 = 180 帧；中央冰环可更大半径。
## 踩上附带滑行（on_ice）；首次踩中仍结算一次伤害。

var frames_left: int = 180
var damage: float = 25.0
var radius_px: float = 36.0
var _spent: bool = false
var _players_on: Array[Node] = []


func _ready() -> void:
	collision_layer = 512
	collision_mask = 8
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius_px
	shape.shape = circle
	add_child(shape)
	area_entered.connect(_on_area)
	area_exited.connect(_on_area_exit)
	var vis := Polygon2D.new()
	vis.name = "IceVis"
	vis.color = Color(0.5, 0.8, 1.0, 0.28)
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(Vector2(cos(a), sin(a)) * radius_px)
	vis.polygon = pts
	add_child(vis)


func _physics_process(_delta: float) -> void:
	frames_left -= 1
	if frames_left <= 0:
		for p in _players_on:
			if is_instance_valid(p) and "on_ice" in p:
				p.on_ice = false
		queue_free()


func _on_area(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null:
		return
	if target.is_in_group("player") or target.is_in_group("run_player"):
		if "on_ice" in target:
			target.on_ice = true
		if not _players_on.has(target):
			_players_on.append(target)
	if _spent or not target.has_method("receive_hit"):
		return
	_spent = true
	target.receive_hit(damage, 0.0, Vector2.DOWN)
	if target.has_method("apply_frost_slow"):
		target.call("apply_frost_slow", 45)


func _on_area_exit(area: Area2D) -> void:
	var target := area.get_parent()
	if target == null:
		return
	if "on_ice" in target:
		target.on_ice = false
	_players_on.erase(target)
