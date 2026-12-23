extends State

## 重击出手。帧数据来自 WeaponDef.heavy；不接轻击连段；收招可翻滚取消。

enum Phase { STARTUP, ACTIVE, RECOVERY }

const BUFFER_FRAMES := 9

var phase: Phase = Phase.STARTUP
var frames_left: int = 0
var attack: AttackDef
var _fully_charged: bool = false
var _lunged: bool = false
var _dash_buffer_left: int = 0
var _damage_scale: float = 1.0


func prepare(fully_charged: bool) -> void:
	_fully_charged = fully_charged


func enter() -> void:
	var body := player()
	preload("res://scripts/audio/audio_manager.gd").cue("slash")
	body.velocity = Vector2.ZERO
	body.attack_combo_index = 99
	_dash_buffer_left = 0
	_lunged = false
	var feel := HitFeel.config()
	_damage_scale = feel.heavy_charge_mult if _fully_charged else 1.0
	attack = body.weapon.heavy
	_hitbox().begin_swing(attack, _damage_scale)
	if Run.active and attack != null:
		var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
		var hs := float(BoonHooks.heavy_hitbox_scale())
		if hs > 1.001:
			var shape := _hitbox().get_node_or_null("CollisionShape2D") as CollisionShape2D
			if shape != null and shape.shape is RectangleShape2D:
				(shape.shape as RectangleShape2D).size = attack.hitbox_size * hs
	_set_phase(Phase.STARTUP, attack.startup)


func exit() -> void:
	_fully_charged = false
	_damage_scale = 1.0
	_hitbox().set_window_active(false)
	_hitbox().set_damage_scale(1.0)


func physics_update(_delta: float) -> void:
	var dash_pressed := Input.is_action_just_pressed("dash")
	if dash_pressed:
		_dash_buffer_left = BUFFER_FRAMES
	if Hitstop.tick():
		return
	if not dash_pressed and _dash_buffer_left > 0:
		_dash_buffer_left -= 1
	var body := player()
	if phase == Phase.STARTUP:
		var direction: Vector2 = body.read_move_input()
		if direction != Vector2.ZERO:
			body.set_facing(direction)
		_hitbox().place()
	elif phase == Phase.RECOVERY and _try_dash_cancel():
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
			if _try_dash_cancel():
				return
		Phase.RECOVERY:
			if not _try_dash_cancel():
				machine.transition(&"Idle", false)


func _set_phase(next: Phase, frames: int) -> void:
	phase = next
	var scaled := frames
	if next != Phase.ACTIVE:
		scaled = maxi(1, roundi(float(frames) * Run.attack_frame_scale()))
	frames_left = scaled
	_hitbox().set_window_active(next == Phase.ACTIVE)
	_hitbox().place()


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
	## 单帧前移，撞墙由 move_and_slide 停下；不改判定尺寸。
	body.velocity = dir.normalized() * (px * 60.0)
	body.move_and_slide()
	body.velocity = Vector2.ZERO


func _try_dash_cancel() -> bool:
	if _dash_buffer_left <= 0:
		return false
	var body := player()
	if body.charges <= 0:
		_dash_buffer_left = 0
		return false
	_dash_buffer_left = 0
	body.arm_dash(body.read_move_input())
	machine.transition(&"Dash", true)
	return true


func _hitbox() -> Area2D:
	return player().get_node("HitboxWeapon")
