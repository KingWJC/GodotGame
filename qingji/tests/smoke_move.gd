extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	if Engine.physics_ticks_per_second != 60:
		_fail("physics ticks expected 60 got %d" % Engine.physics_ticks_per_second)
		_finish()
		return

	_release_move_keys()
	var room := (load("res://scenes/rooms/room_arena.tscn") as PackedScene).instantiate()
	add_child(room)
	var player := room.get_node("YSortEntities/Player") as PlayerController
	if player == null or player.config == null:
		_fail("player or movement config missing")
		_finish()
		return

	await get_tree().physics_frame
	await _assert_wall_blocks(player)
	await _assert_diagonal_speed(player)
	await _assert_dash(player)
	_finish()


func _assert_wall_blocks(player: PlayerController) -> void:
	player.global_position = Vector2(80, 192)
	player.velocity = Vector2.ZERO
	Input.action_press("move_left")
	for _i: int in 40:
		await get_tree().physics_frame
	Input.action_release("move_left")
	if player.global_position.x < 40.0:
		_fail("wall did not block player, x=%.2f" % player.global_position.x)
	await _wait_stopped(player)


func _assert_diagonal_speed(player: PlayerController) -> void:
	player.global_position = Vector2(320, 192)
	player.velocity = Vector2.ZERO
	Input.action_press("move_right")
	Input.action_press("move_down")
	for _i: int in 20:
		await get_tree().physics_frame
	var speed_len := player.velocity.length()
	var ratio := speed_len / player.config.speed
	print("DIAGONAL_SPEED %.4f RATIO %.4f" % [speed_len, ratio])
	if ratio > 1.0 + 0.001:
		_fail("diagonal speed ratio %.4f > 1.0" % ratio)
	if speed_len < player.config.speed * 0.99:
		_fail("diagonal speed %.4f did not reach target %.4f" % [speed_len, player.config.speed])
	Input.action_release("move_right")
	Input.action_release("move_down")
	await _wait_stopped(player)


func _assert_dash(player: PlayerController) -> void:
	player.global_position = Vector2(200, 192)
	player.velocity = Vector2.ZERO
	player.facing = Vector2.RIGHT
	player.aim_pivot.rotation = 0.0
	_spawn_enemy(player.get_parent(), Vector2(250, 192))

	if (player.collision_mask & 4) != 0:
		_fail("player mask includes enemy layer")
	if player.collision_layer != 2 or player.collision_mask != 1:
		_fail("player layer/mask expected 2/1 got %d/%d" % [player.collision_layer, player.collision_mask])

	var expected_dash_frames := player.config.frames_at_60(player.config.dash_duration_seconds)
	var expected_invuln_frames := player.config.frames_at_60(player.config.dash_invuln_seconds)
	var expected_recharge_frames := player.config.frames_at_60(player.config.dash_recharge_seconds)

	var first := await _perform_dash(player)
	print("DASH_MOVE_FRAMES %d" % int(first["move_frames"]))
	print("INVULN_CLOSED_FRAMES %d" % int(first["closed_frames"]))
	print("DASH_DISPLACEMENT %.4f" % float(first["dx"]))

	if int(first["move_frames"]) != expected_dash_frames:
		_fail("dash frames %d expected %d" % [int(first["move_frames"]), expected_dash_frames])
	if bool(first["open_during_invuln"]):
		_fail("hurtbox stayed open during invuln")
	if int(first["closed_frames"]) != expected_invuln_frames:
		_fail("invuln closed frames %d expected %d" % [int(first["closed_frames"]), expected_invuln_frames])
	if absf(float(first["dx"]) - player.config.dash_distance) > 1.0:
		_fail("dash did not pass enemy, dx=%.2f" % float(first["dx"]))
	if player.charges != 1:
		_fail("after first dash charges expected 1 got %d" % player.charges)

	await _gap_frame()
	var second_charges := -1
	var second_recharging := false
	Input.action_press("dash")
	await get_tree().physics_frame
	await get_tree().process_frame
	second_charges = player.charges
	second_recharging = player.is_recharging()
	var started_second := player.is_dashing()
	while player.is_dashing():
		await get_tree().physics_frame
	Input.action_release("dash")

	print("CHARGES_AFTER_SECOND %d RECHARGING %s" % [second_charges, str(second_recharging)])
	if not started_second:
		_fail("second dash did not start")
	if second_charges != 0 or not second_recharging:
		_fail("after two dashes expected cooldown, charges=%d recharging=%s" % [second_charges, str(second_recharging)])

	await _gap_frame()
	Input.action_press("dash")
	await get_tree().physics_frame
	await get_tree().process_frame
	if player.is_dashing():
		_fail("third dash started while cooling down")
	Input.action_release("dash")

	while player.charges < player.config.dash_charges or player.is_recharging() or player.is_dashing():
		await get_tree().physics_frame
	await _gap_frame()
	Input.action_press("dash")
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release("dash")
	if player.charges != player.config.dash_charges - 1:
		_fail("measure dash charges expected %d got %d" % [player.config.dash_charges - 1, player.charges])
	# process_frame 之后紧接着的 physics_frame 不会推进物理，先丢掉这一拍。
	await get_tree().physics_frame
	var recharge_frames := 0
	while player.charges < player.config.dash_charges and recharge_frames < 120:
		await get_tree().physics_frame
		recharge_frames += 1
	print("RECHARGE_FRAMES %d" % recharge_frames)
	if player.charges < player.config.dash_charges:
		_fail("dash charge did not return")
	elif recharge_frames != expected_recharge_frames:
		_fail("recharge frames %d expected %d" % [recharge_frames, expected_recharge_frames])


func _perform_dash(player: PlayerController) -> Dictionary:
	var origin_x := player.global_position.x
	var dash_x := origin_x
	Input.action_press("dash")
	var move_frames := 0
	var closed_frames := 0
	var open_during_invuln := false
	for _i: int in 40:
		await get_tree().physics_frame
		await get_tree().process_frame
		if player.is_dashing():
			move_frames += 1
			dash_x = player.global_position.x
		if player.invulnerable:
			var closed: bool = (not player.hurtbox.monitoring) and (not player.hurtbox.monitorable)
			if closed:
				closed_frames += 1
			else:
				open_during_invuln = true
		elif move_frames > 0 and not player.is_dashing():
			break
	Input.action_release("dash")
	return {
		"move_frames": move_frames,
		"closed_frames": closed_frames,
		"open_during_invuln": open_during_invuln,
		"dx": dash_x - origin_x,
	}


func _spawn_enemy(parent: Node, at: Vector2) -> void:
	var enemy := CharacterBody2D.new()
	enemy.name = "EnemyBody"
	enemy.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	enemy.collision_layer = 4
	enemy.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	enemy.position = at
	enemy.add_child(shape)
	parent.add_child(enemy)


func _wait_stopped(player: PlayerController) -> void:
	for _i: int in 30:
		if player.velocity.length() < 1.0 and not player.is_dashing():
			return
		await get_tree().physics_frame
	player.velocity = Vector2.ZERO


func _gap_frame() -> void:
	Input.action_release("dash")
	await get_tree().physics_frame


func _release_move_keys() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down", "dash"]:
		Input.action_release(action)


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	_release_move_keys()
	if _failures.is_empty():
		print("SMOKE MOVE PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
