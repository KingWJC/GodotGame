extends Area2D

## 冰面滑行区：玩家踩上时 on_ice=true，离开复位。不造成伤害。


func _ready() -> void:
	collision_layer = 0
	collision_mask = 8
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	if get_child_count() == 0:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(96, 64)
		shape.shape = rect
		add_child(shape)
		var vis := Polygon2D.new()
		vis.name = "IceVis"
		vis.color = Color(0.55, 0.82, 1.0, 0.22)
		vis.polygon = PackedVector2Array([
			Vector2(-48, -32), Vector2(48, -32), Vector2(48, 32), Vector2(-48, 32),
		])
		add_child(vis)


func _on_body_entered(body: Node) -> void:
	_set_ice(body, true)


func _on_body_exited(body: Node) -> void:
	_set_ice(body, false)


func _on_area_entered(area: Area2D) -> void:
	if area.get_parent() != null:
		_set_ice(area.get_parent(), true)


func _on_area_exited(area: Area2D) -> void:
	if area.get_parent() != null:
		_set_ice(area.get_parent(), false)


func _set_ice(node: Node, on: bool) -> void:
	if node == null:
		return
	if not (node.is_in_group("player") or node.is_in_group("run_player")):
		return
	if "on_ice" in node:
		node.on_ice = on
