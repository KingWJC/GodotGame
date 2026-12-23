extends State

## 翻滚；无敌窗内轻击 → 冲刺斩；结束后保留 8 帧轻击缓冲。

const STRIKE_BUFFER := 8

var _frames_left: int = 0
var _ghost_left: int = 0
var _ghost_interval: int = 0
var _strike_buffer: int = 0


func exit() -> void:
	player().velocity = Vector2.ZERO
	## 把缓冲挂到玩家，供 Idle/Move 读取。
	var body := player()
	if body != null:
		body.set_meta("dash_strike_buffer", _strike_buffer)


func enter() -> void:
	var body := player()
	preload("res://scripts/audio/audio_manager.gd").cue("dash")
	_frames_left = body.config.frames_at_60(body.config.dash_duration_seconds)
	_strike_buffer = 0
	body.begin_invuln()
	body.set_facing(body.dash_direction)
	var feel := HitFeel.config()
	_ghost_left = feel.ghost_count
	_ghost_interval = maxi(1, int(float(_frames_left) / float(maxi(1, feel.ghost_count))))
	_spawn_one_ghost(body)


func physics_update(delta: float) -> void:
	var body := player()
	body.motor.dash(body, body.dash_direction, body.config, delta)
	if _ghost_left > 0 and _frames_left % _ghost_interval == 0:
		_spawn_one_ghost(body)
	## 无敌窗内轻击 → 立刻冲刺斩。
	if Input.is_action_just_pressed("light_attack") and body.weapon != null:
		if Run.active:
			preload("res://scripts/items/boon_hooks.gd").on_dash_end(body)
		machine.transition(&"DashStrike", true)
		return
	_frames_left -= 1
	if _frames_left > 0:
		return
	if Run.active:
		preload("res://scripts/items/boon_hooks.gd").on_dash_end(body)
	_strike_buffer = STRIKE_BUFFER
	body.set_meta("dash_strike_buffer", _strike_buffer)
	var direction: Vector2 = body.read_move_input()
	if direction != Vector2.ZERO:
		machine.transition(&"Move", false)
	else:
		machine.transition(&"Idle", false)


func _spawn_one_ghost(body: PlayerController) -> void:
	if _ghost_left <= 0:
		return
	var sprite := body.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if sprite == null:
		return
	HitFeel.spawn_ghost(sprite, body)
	_ghost_left -= 1
