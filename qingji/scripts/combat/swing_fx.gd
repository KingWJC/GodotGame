extends AnimatedSprite2D


func _ready() -> void:
	visible = false
	z_index = 2
	animation_finished.connect(hide)


func arm(frames: SpriteFrames, facing: Vector2, distance: float, sprite_scale: float) -> void:
	if frames == null:
		return
	sprite_frames = frames
	var dir := facing
	if dir.length_squared() < 0.0001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	rotation = dir.angle()
	position = dir * distance
	scale = Vector2(sprite_scale, sprite_scale)
	visible = true
	play("play")
