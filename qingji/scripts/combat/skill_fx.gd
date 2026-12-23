extends RefCounted

## 技能/破限表现对象池。挂 RoomHost/SkillFxLayer，切房释放。无 Autoload。
## 通过 preload 调用，避免 class_name 与宿主脚本环依赖。

const GROUP := &"skill_fx"

static var _pool: Array[AnimatedSprite2D] = []
static var _follows: Array[Node2D] = []
static var _host: Node = null
static var _frames_cache: Dictionary = {}


static func reset_pools() -> void:
	_pool.clear()
	_follows.clear()
	_host = null


static func pool_size() -> int:
	return _pool.size()


static func live_count() -> int:
	var n := 0
	for fx: AnimatedSprite2D in _pool:
		if is_instance_valid(fx) and fx.visible:
			n += 1
	for follow: Node2D in _follows:
		if is_instance_valid(follow) and follow.visible:
			n += 1
	return n


static func burst(
	parent: Node,
	frames: SpriteFrames,
	at: Vector2,
	facing: Vector2 = Vector2.DOWN,
	sprite_scale: float = 1.5,
	rotate_to_facing: bool = false,
	modulate: Color = Color.WHITE
) -> AnimatedSprite2D:
	var host := _ensure_host(parent)
	if host == null or frames == null or not frames.has_animation("play"):
		return null
	var fx := _acquire(host)
	fx.sprite_frames = frames
	fx.scale = Vector2(sprite_scale, sprite_scale)
	fx.modulate = modulate
	fx.rotation = facing.normalized().angle() if rotate_to_facing and facing.length_squared() > 0.0001 else 0.0
	fx.global_position = at
	fx.visible = true
	fx.z_index = 8
	if not fx.is_in_group(GROUP):
		fx.add_to_group(GROUP)
	fx.play("play")
	if not fx.animation_finished.is_connected(_on_burst_finished):
		fx.animation_finished.connect(_on_burst_finished.bind(fx))
	return fx


static func burst_path(
	parent: Node,
	frames_path: String,
	at: Vector2,
	facing: Vector2 = Vector2.DOWN,
	sprite_scale: float = 1.5,
	rotate_to_facing: bool = false,
	modulate: Color = Color.WHITE
) -> AnimatedSprite2D:
	return burst(parent, _frames(frames_path), at, facing, sprite_scale, rotate_to_facing, modulate)


## 兼容旧调用。
static func flash_body(body: CanvasItem, tint: Color, seconds: float = 0.16) -> void:
	if body == null:
		return
	var previous := body.modulate
	body.modulate = tint
	var tree := body.get_tree()
	if tree == null:
		body.modulate = previous
		return
	## 轻微挤压提亮（程序动画，不依赖新状态）。
	var base_scale := Vector2.ONE
	var body_id := body.get_instance_id()
	if body is Node2D:
		base_scale = (body as Node2D).scale
		(body as Node2D).scale = base_scale * Vector2(1.08, 0.92)
	tree.create_timer(seconds).timeout.connect(func() -> void:
		var node := instance_from_id(body_id) as CanvasItem
		if node == null:
			return
		node.modulate = previous
		if node is Node2D:
			(node as Node2D).scale = base_scale
	)


static func follow_aura(
	body: Node2D,
	frames_path: String,
	life_frames: int,
	sprite_scale: float = 2.2,
	modulate: Color = Color.WHITE,
	offset: Vector2 = Vector2(0, -4)
) -> Node2D:
	if body == null or life_frames <= 0:
		return null
	var host := _ensure_host(body.get_parent())
	if host == null:
		return null
	var frames := _frames(frames_path)
	if frames == null:
		return null
	var wrap := Node2D.new()
	wrap.name = "SkillAura"
	wrap.z_index = 7
	wrap.add_to_group(GROUP)
	host.add_child(wrap)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = frames
	spr.scale = Vector2(sprite_scale, sprite_scale)
	spr.modulate = modulate
	spr.position = offset
	wrap.add_child(spr)
	if frames.has_animation("play"):
		spr.play("play")
	_follows.append(wrap)
	if host.has_method("run_follow"):
		host.call("run_follow", wrap, body, life_frames)
	return wrap


static func note_follow_freed(wrap: Node2D) -> void:
	_follows.erase(wrap)


static func shake(amount: float = 0.35) -> void:
	var cam := HitFeel.camera()
	if cam != null and cam.has_method("shake"):
		cam.call("shake", amount)


static func punch(amount: float = -1.0) -> void:
	var cam := HitFeel.camera()
	if cam != null and cam.has_method("punch"):
		cam.call("punch", amount)


static func _frames(path: String) -> SpriteFrames:
	if _frames_cache.has(path):
		return _frames_cache[path] as SpriteFrames
	var loaded := load(path)
	if loaded is SpriteFrames:
		_frames_cache[path] = loaded
		return loaded as SpriteFrames
	return null


static func _ensure_host(fallback_parent: Node) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	if is_instance_valid(_host) and _host.is_inside_tree():
		return _host
	var room_host := tree.get_first_node_in_group("room_host")
	var parent: Node = room_host if room_host != null else fallback_parent
	if parent == null:
		parent = tree.current_scene
	if parent == null:
		parent = tree.root
	var layer := parent.get_node_or_null("SkillFxLayer")
	if layer == null:
		var host_script := load("res://scripts/combat/skill_fx_host.gd") as GDScript
		layer = host_script.new() as Node2D
		layer.name = "SkillFxLayer"
		parent.add_child(layer)
	_host = layer
	return _host


static func _acquire(host: Node) -> AnimatedSprite2D:
	for fx: AnimatedSprite2D in _pool:
		if is_instance_valid(fx) and not fx.visible:
			if fx.get_parent() != host:
				host.add_child(fx)
			return fx
	var fx2 := AnimatedSprite2D.new()
	fx2.visible = false
	fx2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(fx2)
	_pool.append(fx2)
	return fx2


static func _on_burst_finished(fx: AnimatedSprite2D) -> void:
	if not is_instance_valid(fx):
		return
	fx.visible = false
	fx.stop()
	fx.sprite_frames = null

