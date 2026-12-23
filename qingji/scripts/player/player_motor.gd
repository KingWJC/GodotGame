class_name PlayerMotor
extends Node

## 八方向移动。输入先归一化，斜向速度不超过 speed。无重力。


func move(body: CharacterBody2D, direction: Vector2, config: MovementConfig, delta: float) -> void:
	if delta <= 0.0:
		return
	var speed_mult := Run.speed_multiplier()
	var accel := config.acceleration
	var friction := config.friction
	## H6：霜减速 / 冰面滑行（加速度与摩擦下调）。
	if "frost_slow_frames" in body and int(body.frost_slow_frames) > 0:
		speed_mult *= 0.65
	if "on_ice" in body and bool(body.on_ice):
		accel *= 0.42
		friction *= 0.28
		speed_mult *= 1.08
	if direction.length_squared() > 0.0:
		var wish := direction.normalized()
		body.velocity = body.velocity.move_toward(wish * config.speed * speed_mult, accel * delta)
	else:
		body.velocity = body.velocity.move_toward(Vector2.ZERO, friction * delta)
	body.move_and_slide()


func dash(body: CharacterBody2D, direction: Vector2, config: MovementConfig, delta: float) -> void:
	if delta <= 0.0 or direction.length_squared() == 0.0:
		return
	var frames := config.frames_at_60(config.dash_duration_seconds)
	var step := config.dash_distance / float(frames)
	body.velocity = direction.normalized() * (step / delta)
	body.move_and_slide()
