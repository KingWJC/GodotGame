class_name HitFeel
extends RefCounted

## 命中表现入口。无 Autoload；池挂在当前场景，切房随 RoomHost 释放。

const FLASH_SHADER_PATH := "res://assets/shaders/flash_white.gdshader"
const SPARK_TEX_PATH := "res://assets/art/fx/hit_spark.png"

static var _numbers: Array[Node2D] = []
static var _sparks: Array[Node2D] = []
static var _ghosts: Array[Node2D] = []
static var _pool_host: Node = null
static var _flash_mat_cache: Dictionary = {}
const FEEL_FX_SCRIPT := preload("res://scripts/combat/feel_fx_host.gd")


static func config() -> FeelConfig:
	var loaded := load("res://data/config/feel.tres")
	if loaded is FeelConfig:
		return loaded as FeelConfig
	return FeelConfig.new()


static func reset_pools() -> void:
	_numbers.clear()
	_sparks.clear()
	_ghosts.clear()
	_pool_host = null
	_flash_mat_cache.clear()


static func number_pool_size() -> int:
	return _numbers.size()


static func spark_pool_size() -> int:
	return _sparks.size()


static func active_sparks() -> int:
	var n := 0
	for spark: Node2D in _sparks:
		if is_instance_valid(spark) and spark.visible:
			n += 1
	return n


static func on_enemy_hit(target: Node2D, amount: float, blocked: bool = false, is_crit: bool = false) -> void:
	var feel := config()
	_shake(feel.shake_block if blocked else feel.shake_hit)
	_punch()
	spawn_number(target, amount, is_crit)
	spawn_sparks(target.global_position, blocked)
	flash_sprite(target, Color.WHITE if not blocked else Color(0.55, 0.75, 1.0, 1.0), feel.flash_frames)


## 轻击连段启动：脚下/身侧罗马数字感脉冲（I/II/III）。
static func combo_mark(body: Node2D, combo_index: int) -> void:
	if body == null:
		return
	var labels := ["I", "II", "III"]
	var idx := clampi(combo_index, 0, 2)
	var colors := [
		Color(0.95, 0.92, 0.75, 1.0),
		Color(1.0, 0.85, 0.45, 1.0),
		Color(1.0, 0.55, 0.35, 1.0),
	]
	spawn_float_label(body.global_position + Vector2(0, -22), labels[idx], colors[idx], 0.9 + 0.15 * float(idx))
	if combo_index >= 1:
		_shake(0.12 + 0.1 * float(combo_index))


static func combo_hit_feedback(combo_index: int, is_crit: bool) -> void:
	var feel := config()
	var shake := feel.shake_hit * (1.0 + 0.22 * float(clampi(combo_index, 0, 2)))
	if is_crit:
		shake *= 1.25
	_shake(shake)
	if combo_index >= 2:
		_punch()


## 祝福/遗物触发的彩色脉冲，让构筑「看得见」。
static func proc_pulse(at: Vector2, color: Color, label: String = "") -> void:
	spawn_sparks_colored(at, color, 7)
	if label != "":
		spawn_float_label(at + Vector2(0, -16), label, color, 1.0)


static func spawn_sparks_colored(at: Vector2, color: Color, count: int = 5) -> void:
	var feel := config()
	var host := _host()
	if host == null:
		return
	var seed_i := int(at.x * 13.0 + at.y * 7.0 + float(Time.get_ticks_msec()))
	var n := clampi(count, 1, feel.spark_count + 4)
	for i in n:
		var spark := _acquire_spark(host)
		var ang := float((seed_i + i * 47) % 360) * TAU / 360.0
		var speed := feel.spark_speed * (0.65 + float((seed_i + i * 13) % 50) / 100.0)
		if spark.has_method("arm"):
			spark.call("arm", at, Vector2.from_angle(ang) * speed, color)


static func spawn_float_label(at: Vector2, text: String, color: Color, scale_v: float = 1.0) -> void:
	var host := _host()
	if host == null:
		return
	var lab := Label.new()
	lab.text = text
	lab.z_index = 40
	lab.modulate = color
	lab.add_theme_font_size_override("font_size", int(round(12.0 * scale_v)))
	lab.position = at
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(lab)
	var tw := lab.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lab, "position:y", at.y - 22.0, 0.45)
	tw.tween_property(lab, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(lab.queue_free)


static func on_player_hurt(target: Node2D) -> void:
	var feel := config()
	_shake(feel.shake_player_hurt)
	flash_sprite(target, Color(1.0, 0.45, 0.45, 1.0), feel.flash_frames)


static func spawn_number(anchor: Node2D, amount: float, is_crit: bool = false) -> void:
	spawn_number_styled(anchor, amount, &"crit" if is_crit else &"")


static func spawn_number_styled(anchor: Node2D, amount: float, style: StringName) -> void:
	var host := _host()
	if host == null or anchor == null:
		return
	var node := _acquire_number(host)
	node.global_position = anchor.global_position + Vector2(0, -8)
	if node.has_method("arm"):
		node.call("arm", amount, style == &"crit", style)


static func spawn_sparks(at: Vector2, blocked: bool = false) -> void:
	var feel := config()
	var host := _host()
	if host == null:
		return
	var color := Color(0.55, 0.8, 1.0, 1.0) if blocked else Color(1.0, 0.85, 0.35, 1.0)
	var seed_i := int(at.x * 13.0 + at.y * 7.0 + float(Time.get_ticks_msec()))
	for i in feel.spark_count:
		var spark := _acquire_spark(host)
		var ang := float((seed_i + i * 47) % 360) * TAU / 360.0
		var speed := feel.spark_speed * (0.65 + float((seed_i + i * 13) % 50) / 100.0)
		if spark.has_method("arm"):
			spark.call("arm", at, Vector2.from_angle(ang) * speed, color)


static func flash_sprite(root: Node, color: Color, frames: int) -> void:
	var sprite := _find_sprite(root)
	if sprite == null:
		return
	var mat := sprite.material as ShaderMaterial
	var shader := load(FLASH_SHADER_PATH) as Shader
	if shader == null:
		return
	if mat == null or mat.shader != shader:
		mat = ShaderMaterial.new()
		mat.shader = shader
		sprite.material = mat
	mat.set_shader_parameter("flash_color", color)
	mat.set_shader_parameter("flash", 1.0)
	var id := sprite.get_instance_id()
	_flash_mat_cache[id] = frames
	if not sprite.is_connected("tree_exiting", _on_sprite_exit):
		sprite.tree_exiting.connect(_on_sprite_exit.bind(sprite))
	_tick_flash(sprite, frames)


static func spawn_ghost(from: AnimatedSprite2D, parent: Node) -> void:
	if from == null or parent == null or from.sprite_frames == null:
		return
	var feel := config()
	var host := _host()
	if host == null:
		return
	var ghost := _acquire_ghost(host) as AnimatedSprite2D
	ghost.sprite_frames = from.sprite_frames
	ghost.animation = from.animation
	ghost.frame = from.frame
	ghost.flip_h = from.flip_h
	ghost.offset = from.offset
	ghost.scale = from.scale
	ghost.global_position = from.global_position
	ghost.modulate = Color(1, 1, 1, feel.ghost_alpha)
	ghost.z_index = from.z_index - 1
	ghost.visible = true
	_fade_ghost(ghost, feel.ghost_life_frames)


static func recycle_ghost(ghost: Node2D) -> void:
	if ghost == null or not is_instance_valid(ghost):
		return
	ghost.visible = false
	ghost.modulate = Color(1, 1, 1, 1)
	if ghost is AnimatedSprite2D:
		(ghost as AnimatedSprite2D).sprite_frames = null


static func camera() -> Camera2D:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var node := tree.get_first_node_in_group("room_camera")
	return node as Camera2D


static func _shake(amount: float) -> void:
	var cam := camera()
	if cam != null and cam.has_method("shake"):
		cam.call("shake", amount)


static func _punch() -> void:
	var cam := camera()
	if cam != null and cam.has_method("punch"):
		cam.call("punch")


static func fx_host() -> Node:
	return _host()


static func _host() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	if is_instance_valid(_pool_host) and _pool_host.is_inside_tree():
		return _pool_host
	var room_host := tree.get_first_node_in_group("room_host")
	if room_host != null:
		var fx := room_host.get_node_or_null("FeelFx")
		if fx == null:
			fx = FEEL_FX_SCRIPT.new() as Node2D
			fx.name = "FeelFx"
			room_host.add_child(fx)
		_pool_host = fx
		return _pool_host
	var root := tree.current_scene
	if root == null:
		root = tree.root
	var fx2 := root.get_node_or_null("FeelFx")
	if fx2 == null:
		fx2 = FEEL_FX_SCRIPT.new() as Node2D
		fx2.name = "FeelFx"
		root.add_child(fx2)
	_pool_host = fx2
	return _pool_host


static func _acquire_number(host: Node) -> Node2D:
	for node: Node2D in _numbers:
		if is_instance_valid(node) and not node.visible:
			if node.get_parent() != host:
				host.add_child(node)
			return node
	var script := load("res://scripts/combat/damage_number.gd") as GDScript
	var node2: Node2D = script.new() as Node2D
	host.add_child(node2)
	_numbers.append(node2)
	return node2


static func _acquire_spark(host: Node) -> Node2D:
	for node: Node2D in _sparks:
		if is_instance_valid(node) and not node.visible:
			if node.get_parent() != host:
				host.add_child(node)
			return node
	var script := load("res://scripts/combat/hit_spark.gd") as GDScript
	var node2: Node2D = script.new() as Node2D
	host.add_child(node2)
	_sparks.append(node2)
	return node2


static func _acquire_ghost(host: Node) -> Node2D:
	for node: Node2D in _ghosts:
		if is_instance_valid(node) and not node.visible:
			if node.get_parent() != host:
				host.add_child(node)
			return node
	var ghost := AnimatedSprite2D.new()
	ghost.visible = false
	host.add_child(ghost)
	_ghosts.append(ghost)
	return ghost


static func _find_sprite(root: Node) -> CanvasItem:
	if root == null:
		return null
	var direct := root.get_node_or_null("Sprite2D") as CanvasItem
	if direct != null:
		return direct
	for child in root.get_children():
		if child is AnimatedSprite2D or child is Sprite2D:
			return child as CanvasItem
	return null


static func _tick_flash(sprite: CanvasItem, frames: int) -> void:
	var host := _host()
	if host == null or not is_instance_valid(sprite):
		return
	## 挂到 FeelFx 上跑协程，避免 static/RefCounted 上 await 丢失。
	host.call_deferred("_run_feel_flash", sprite, frames)


static func _fade_ghost(ghost: CanvasItem, frames: int) -> void:
	var host := _host()
	if host == null:
		if is_instance_valid(ghost):
			ghost.queue_free()
		return
	host.call_deferred("_run_feel_ghost", ghost, frames)


static func _on_sprite_exit(sprite: CanvasItem) -> void:
	if sprite != null:
		_flash_mat_cache.erase(sprite.get_instance_id())
