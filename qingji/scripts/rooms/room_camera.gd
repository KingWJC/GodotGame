extends Camera2D

## H3 房间镜头：大房 follow（平滑 + lookahead + deadzone + limit），小房 center。
## 保留 shake/punch；默认 zoom=1（禁止非整数 zoom）。

const VIEW_W := 960.0
const VIEW_H := 540.0

var trauma: float = 0.0
var _punch: float = 0.0
var _base_zoom := Vector2.ONE
var _feel: FeelConfig
var _camera_mode: String = "follow"
var _room_size: Vector2i = Vector2i(960, 540)
var _deadzone := Vector2(56.0, 40.0)


func _ready() -> void:
	add_to_group("room_camera")
	make_current()
	_base_zoom = Vector2.ONE
	zoom = Vector2.ONE
	_feel = _load_feel()


func configure_room(size: Vector2i, mode: String) -> void:
	_room_size = size
	_camera_mode = mode if mode != "" else "follow"
	limit_left = 0
	limit_top = 0
	limit_right = size.x
	limit_bottom = size.y
	limit_smoothed = true
	position_smoothing_enabled = false ## 自管 lerp，避免与 trauma offset 打架
	drag_horizontal_enabled = false
	drag_vertical_enabled = false
	zoom = Vector2.ONE
	_base_zoom = Vector2.ONE
	if _camera_mode == "center":
		global_position = Vector2(size) * 0.5
	else:
		## 开局先对准出生点/玩家，避免大房黑屏一角
		var player := _find_player()
		if player != null:
			global_position = _clamp_cam(player.global_position)
		else:
			global_position = _clamp_cam(Vector2(size) * 0.35)
	make_current()


func shake(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func punch(amount: float = -1.0) -> void:
	var feel := _feel if _feel != null else _load_feel()
	var value := amount if amount >= 0.0 else feel.zoom_punch
	_punch = maxf(_punch, value)


func _physics_process(delta: float) -> void:
	var feel := _feel if _feel != null else _load_feel()
	if _camera_mode != "center":
		var player := _find_player()
		if player != null:
			var ahead := Vector2.ZERO
			if player is PlayerController:
				var body := player as PlayerController
				var face := body.facing
				if face.length_squared() < 0.0001 and body.velocity.length_squared() > 1.0:
					face = body.velocity.normalized()
				ahead = face * feel.look_ahead
			var desired := player.global_position + ahead
			## deadzone：玩家在区内不追，出区才跟
			var delta_pos := desired - global_position
			var target := global_position
			if absf(delta_pos.x) > _deadzone.x:
				target.x = desired.x - signf(delta_pos.x) * _deadzone.x
			if absf(delta_pos.y) > _deadzone.y:
				target.y = desired.y - signf(delta_pos.y) * _deadzone.y
			target = _clamp_cam(target)
			var t := clampf(feel.follow_lerp * delta, 0.0, 1.0)
			global_position = global_position.lerp(target, t)
			global_position = _clamp_cam(global_position)
	else:
		global_position = Vector2(_room_size) * 0.5

	if trauma > 0.0:
		trauma = maxf(0.0, trauma - feel.trauma_decay * delta)
	if _punch > 0.0:
		_punch = maxf(0.0, _punch - feel.zoom_recover * delta)

	var shake_offset := Vector2.ZERO
	if trauma > 0.0:
		var seed_t := float(Time.get_ticks_msec()) * 0.001
		var mag := feel.shake_max_offset * trauma * trauma
		shake_offset = Vector2(
			sin(seed_t * 37.1) * mag,
			cos(seed_t * 53.7) * mag
		)
	offset = shake_offset
	## punch 只做极轻缩放，仍保持近 1（避免非整数观感）；上限很小
	var z := 1.0 - minf(_punch, 0.06)
	zoom = Vector2(z, z)


func _clamp_cam(pos: Vector2) -> Vector2:
	var half := Vector2(VIEW_W, VIEW_H) * 0.5
	var max_x := maxf(float(_room_size.x) - half.x, half.x)
	var max_y := maxf(float(_room_size.y) - half.y, half.y)
	return Vector2(
		clampf(pos.x, half.x, max_x),
		clampf(pos.y, half.y, max_y)
	)


func _find_player() -> Node2D:
	var player := get_parent().get_node_or_null("YSortEntities/Player") as Node2D
	if player != null and is_instance_valid(player):
		return player
	var run_player := get_tree().get_first_node_in_group("run_player")
	if run_player is Node2D:
		return run_player as Node2D
	return null


func _load_feel() -> FeelConfig:
	var loaded := load("res://data/config/feel.tres")
	if loaded is FeelConfig:
		_feel = loaded as FeelConfig
		return _feel
	_feel = FeelConfig.new()
	return _feel
