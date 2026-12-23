extends State


func physics_update(delta: float) -> void:
	var body := player()
	if body.wants_dash():
		body.arm_dash(body.read_move_input())
		machine.transition(&"Dash", true)
		return
	if body.wants_heavy_attack():
		machine.transition(&"ChargeHeavy", true)
		return
	if body.wants_light_attack():
		if _consume_dash_strike(body):
			machine.transition(&"DashStrike", true)
			return
		machine.transition(&"Attack", true)
		return
	_tick_dash_strike_buffer(body)
	var direction: Vector2 = body.read_move_input()
	if direction != Vector2.ZERO:
		machine.transition(&"Move", true)
		return
	body.motor.move(body, Vector2.ZERO, body.config, delta)


func _consume_dash_strike(body: PlayerController) -> bool:
	if body == null or not body.has_meta("dash_strike_buffer"):
		return false
	var left := int(body.get_meta("dash_strike_buffer"))
	body.set_meta("dash_strike_buffer", 0)
	return left > 0


func _tick_dash_strike_buffer(body: PlayerController) -> void:
	if body == null or not body.has_meta("dash_strike_buffer"):
		return
	var left := int(body.get_meta("dash_strike_buffer"))
	if left <= 0:
		return
	body.set_meta("dash_strike_buffer", left - 1)
