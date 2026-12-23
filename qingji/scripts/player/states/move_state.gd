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
		if body.has_meta("dash_strike_buffer") and int(body.get_meta("dash_strike_buffer")) > 0:
			body.set_meta("dash_strike_buffer", 0)
			machine.transition(&"DashStrike", true)
			return
		machine.transition(&"Attack", true)
		return
	if body.has_meta("dash_strike_buffer"):
		var left := int(body.get_meta("dash_strike_buffer"))
		if left > 0:
			body.set_meta("dash_strike_buffer", left - 1)
	var direction: Vector2 = body.read_move_input()
	if direction == Vector2.ZERO:
		machine.transition(&"Idle", false)
		body.motor.move(body, Vector2.ZERO, body.config, delta)
		return
	body.set_facing(direction)
	body.motor.move(body, direction, body.config, delta)
