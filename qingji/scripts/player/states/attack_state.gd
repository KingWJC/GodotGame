extends State

enum Phase { STARTUP, ACTIVE, RECOVERY }

const BUFFER_FRAMES := 14 ## 类哈迪斯：收招窗更宽，连招更稳

var combo_index: int = 0
var phase: Phase = Phase.STARTUP
var frames_left: int = 0
var buffer_left: int = 0
var attack: AttackDef
var _swallow_press: bool = false
var _pressed_this_frame: bool = false
var _dash_buffer_left: int = 0
var _lunged: bool = false


func enter() -> void:
	var body := player()
	body.velocity = Vector2.ZERO
	combo_index = 0
	buffer_left = 0
	_swallow_press = true
	_dash_buffer_left = 0
	_lunged = false
	_begin_swing()


func exit() -> void:
	var hitbox: Area2D = player().get_node("HitboxWeapon")
	hitbox.set_window_active(false)


func physics_update(_delta: float) -> void:
	_remember_press()
	var dash_pressed := Input.is_action_just_pressed("dash")
	if dash_pressed:
		_dash_buffer_left = BUFFER_FRAMES
	if Hitstop.tick():
		return
	_tick_buffer()
	if not dash_pressed and _dash_buffer_left > 0:
		_dash_buffer_left -= 1
	var body := player()
	if phase == Phase.STARTUP:
		var direction: Vector2 = body.read_move_input()
		if direction != Vector2.ZERO:
			body.set_facing(direction)
		_hitbox().place()
	elif phase == Phase.RECOVERY and _wants_chain():
		_chain()
		return
	elif phase == Phase.RECOVERY and _try_dash_cancel():
		return
	## 判定末段也可接招（不等完全进入收招）。
	if phase == Phase.ACTIVE and frames_left <= 3 and _wants_chain():
		_chain()
		return
	if phase == Phase.ACTIVE:
		_hitbox().poll_hits()
	frames_left -= 1
	if frames_left > 0:
		return
	match phase:
		Phase.STARTUP:
			_apply_lunge()
			_set_phase(Phase.ACTIVE, attack.active)
		Phase.ACTIVE:
			_set_phase(Phase.RECOVERY, attack.recovery)
			if _wants_chain():
				_chain()
			elif _try_dash_cancel():
				return
		Phase.RECOVERY:
			if not _try_dash_cancel():
				machine.transition(&"Idle", false)


func _begin_swing() -> void:
	var body := player()
	attack = body.weapon.light_at(combo_index)
	body.attack_combo_index = combo_index
	buffer_left = 0
	_lunged = false
	_hitbox().begin_swing(attack)
	_set_phase(Phase.STARTUP, attack.startup)
	## 每段独立挥砍音；连段音调由 AudioManager 相位表自然错开。
	preload("res://scripts/audio/audio_manager.gd").cue("slash")
	HitFeel.combo_mark(body, combo_index)


func _apply_lunge() -> void:
	if _lunged:
		return
	_lunged = true
	var feel := HitFeel.config()
	var px := feel.attack_lunge_px
	if px <= 0.0:
		return
	var body := player()
	var dir: Vector2 = body.facing
	if dir.length_squared() < 0.0001:
		dir = Vector2.RIGHT
	body.velocity = dir.normalized() * (px * 60.0)
	body.move_and_slide()
	body.velocity = Vector2.ZERO


func _set_phase(next: Phase, frames: int) -> void:
	phase = next
	var scaled := frames
	if next != Phase.ACTIVE:
		scaled = maxi(1, roundi(float(frames) * Run.attack_frame_scale()))
	frames_left = scaled
	_hitbox().set_window_active(next == Phase.ACTIVE)
	_hitbox().place()


func _chain() -> void:
	combo_index += 1
	_begin_swing()


func _wants_chain() -> bool:
	return buffer_left > 0 and combo_index < 2


func _try_dash_cancel() -> bool:
	if _dash_buffer_left <= 0 or _wants_chain():
		return false
	var body := player()
	if body.charges <= 0:
		_dash_buffer_left = 0
		return false
	_dash_buffer_left = 0
	body.arm_dash(body.read_move_input())
	machine.transition(&"Dash", true)
	return true


func _remember_press() -> void:
	_pressed_this_frame = false
	if _swallow_press:
		_swallow_press = false
		return
	if Input.is_action_just_pressed("light_attack"):
		buffer_left = BUFFER_FRAMES
		_pressed_this_frame = true


func _tick_buffer() -> void:
	if _pressed_this_frame or buffer_left <= 0:
		return
	buffer_left -= 1


func _hitbox() -> Area2D:
	return player().get_node("HitboxWeapon")
