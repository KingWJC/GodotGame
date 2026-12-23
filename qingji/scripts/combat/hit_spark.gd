extends Node2D

## 命中火花池条目。短位移后回收。

const CELL := 10

var _vel: Vector2 = Vector2.ZERO
var _left: int = 0
var _sprite: Sprite2D
var _armed: bool = false


func _ready() -> void:
	visible = false
	z_index = 18
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var atlas := AtlasTexture.new()
		atlas.atlas = load(HitFeel.SPARK_TEX_PATH) as Texture2D
		## 70x8 → 7 格约 10px。
		var seed_i := int(Time.get_ticks_msec()) % 7
		atlas.region = Rect2(seed_i * CELL, 0, CELL, 8)
		_sprite.texture = atlas
		_sprite.centered = true
		add_child(_sprite)
	set_physics_process(false)


func arm(at: Vector2, velocity: Vector2, color: Color) -> void:
	if _sprite == null:
		_ready()
	global_position = at
	_vel = velocity
	_left = 12
	modulate = color
	var atlas := _sprite.texture as AtlasTexture
	if atlas != null:
		var seed_i: int = absi(int(at.x + at.y + velocity.x * 3.0)) % 7
		atlas.region = Rect2(seed_i * CELL, 0, CELL, 8)
	visible = true
	_armed = true
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _armed:
		return
	global_position += _vel * delta
	_vel *= 0.88
	_left -= 1
	var a := float(_left) / 12.0
	modulate.a = a
	if _left <= 0:
		_recycle()


func _recycle() -> void:
	_armed = false
	visible = false
	set_physics_process(false)
