extends State

## 右键按住蓄力。满蓄力阈值/可否移动/翻滚取消见 FeelConfig（占位）。

var _charged: bool = false
var _frames_held: int = 0
var _need_frames: int = 36


func enter() -> void:
	var body := player()
	body.velocity = Vector2.ZERO
	body.attack_combo_index = -1
	_charged = false
	_frames_held = 0
	var feel := HitFeel.config()
	var charge_sec := feel.heavy_charge_seconds
	if Run.active:
		var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
		charge_sec *= float(BoonHooks.charge_time_scale())
	_need_frames = maxi(1, roundi(charge_sec * 60.0))


func exit() -> void:
	player().velocity = Vector2.ZERO


func physics_update(delta: float) -> void:
	var body := player()
	if not body.can_combat_input():
		machine.transition(&"Idle", false)
		return
	var feel := HitFeel.config()
	if feel.heavy_charge_dash_cancel and body.wants_dash():
		body.arm_dash(body.read_move_input())
		machine.transition(&"Dash", true)
		return
	if feel.heavy_charge_lock_move:
		body.velocity = Vector2.ZERO
	else:
		var direction: Vector2 = body.read_move_input()
		if direction != Vector2.ZERO:
			body.set_facing(direction)
			body.motor.move(body, direction, body.config, delta)
		else:
			body.motor.move(body, Vector2.ZERO, body.config, delta)
	_frames_held += 1
	if _frames_held >= _need_frames:
		_charged = true
	if Input.is_action_pressed("heavy_attack"):
		return
	## 松开出手；满蓄力标记写入 HeavyAttack。
	var heavy := machine.get_node("HeavyAttack")
	if heavy != null and heavy.has_method("prepare"):
		heavy.call("prepare", _charged)
	machine.transition(&"HeavyAttack", true)
