extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	_release_all()
	Hitstop.frames_left = 0
	await _assert_heavy_damage_and_frames()
	await _assert_dash_cancel()
	await _assert_knockback()
	_finish()


func _assert_heavy_damage_and_frames() -> void:
	var player := _spawn_player(Vector2(120, 160))
	var dummy := _spawn_dummy(player.global_position + Vector2(28, 0))
	await get_tree().physics_frame
	var weapon := player.weapon
	var heavy := weapon.heavy
	print("HEAVY_FRAMES startup=%d active=%d recovery=%d total=%d" % [
		heavy.startup, heavy.active, heavy.recovery, heavy.total_frames()
	])
	var base := Damage.compute(weapon.base_damage, 0.0, heavy.motion, 0.0, false)
	var feel := HitFeel.config()
	var expected_tap := base
	var expected_full := base * feel.heavy_charge_mult

	## 未蓄满：按一下立刻松。
	dummy.hp = dummy.max_hp
	dummy.hits = 0
	dummy.last_damage = 0.0
	player.crit_mode = 0
	player.might = 0
	Hitstop.frames_left = 0
	await _tap_heavy(1)
	if not await _wait_hits(dummy, 1, 180):
		_fail("tap heavy did not land")
		return
	print("HEAVY_TAP %.4f expected %.4f" % [dummy.last_damage, expected_tap])
	if absf(dummy.last_damage - expected_tap) > 0.05:
		_fail("tap heavy damage %.4f != %.4f" % [dummy.last_damage, expected_tap])
	await _wait_idle(player)
	var sm := player.state_machine
	var idle_cur: Node = sm.current
	if idle_cur == null or idle_cur.name != "Idle":
		_fail("after heavy expected Idle got %s" % (idle_cur.name if idle_cur else "null"))

	## 满蓄力：按住超过 charge 帧。
	dummy.hp = dummy.max_hp
	dummy.hits = 0
	dummy.last_damage = 0.0
	Hitstop.frames_left = 0
	var hold := maxi(1, roundi(feel.heavy_charge_seconds * 60.0)) + 2
	await _hold_heavy(hold)
	if not await _wait_hits(dummy, 1, 180):
		_fail("charged heavy did not land")
		return
	print("HEAVY_FULL %.4f expected %.4f ratio %.4f" % [
		dummy.last_damage, expected_full, dummy.last_damage / maxf(0.001, expected_tap)
	])
	if absf(dummy.last_damage - expected_full) > 0.05:
		_fail("full heavy damage %.4f != %.4f" % [dummy.last_damage, expected_full])
	var ratio := dummy.last_damage / maxf(0.001, expected_tap)
	if absf(ratio - feel.heavy_charge_mult) > 0.02:
		_fail("charge ratio %.4f != %.2f" % [ratio, feel.heavy_charge_mult])
	await _wait_idle(player)
	player.queue_free()
	dummy.queue_free()
	await get_tree().physics_frame


func _assert_dash_cancel() -> void:
	var player := _spawn_player(Vector2(200, 180))
	player.charges = 2
	await get_tree().physics_frame
	## 蓄力中翻滚取消。
	Input.action_press("heavy_attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not player.is_charging_heavy():
		_fail("did not enter ChargeHeavy")
	Input.action_press("dash")
	await get_tree().physics_frame
	Input.action_release("dash")
	Input.action_release("heavy_attack")
	await get_tree().physics_frame
	if not player.is_dashing():
		_fail("charge was not dash-cancelled")
	await _wait_not_dashing(player)
	## 重击收招翻滚取消。
	Hitstop.frames_left = 0
	await _hold_heavy(maxi(1, roundi(HitFeel.config().heavy_charge_seconds * 60.0)) + 1)
	## 等进入 recovery 再按翻滚。
	var cancelled := false
	for _i in 80:
		var cur: Node = player.state_machine.current
		if cur != null and cur.name == "HeavyAttack":
			var phase: Variant = cur.get("phase")
			if phase != null and int(phase) == 2:
				Input.action_press("dash")
				await get_tree().physics_frame
				Input.action_release("dash")
				await get_tree().physics_frame
				if player.is_dashing():
					cancelled = true
				break
		await get_tree().physics_frame
	if not cancelled:
		_fail("heavy recovery dash cancel failed")
	_release_all()
	await _wait_idle(player)
	player.queue_free()
	await get_tree().physics_frame


func _assert_knockback() -> void:
	var player := _spawn_player(Vector2(160, 200))
	player.facing = Vector2.RIGHT
	var bandit := _spawn_enemy("bandit", player.global_position + Vector2(36, 0))
	bandit.ai_enabled = false
	bandit.hp = 5000.0
	var boss := _spawn_enemy("boss", player.global_position + Vector2(36, 40))
	boss.ai_enabled = false
	boss.hp = 5000.0
	await get_tree().physics_frame
	var b0 := bandit.global_position
	var o0 := boss.global_position
	## 直接调用 receive_hit，避开命中几何，断言冲量位移。
	var kb := 100.0
	bandit.receive_hit(1.0, kb, Vector2.RIGHT)
	boss.receive_hit(1.0, kb, Vector2.RIGHT)
	for _i in 20:
		await get_tree().physics_frame
	var bandit_dx := bandit.global_position.x - b0.x
	var boss_dx := boss.global_position.x - o0.x
	print("KNOCKBACK bandit_dx=%.2f boss_dx=%.2f resist=%.2f/%.2f" % [
		bandit_dx, boss_dx, bandit.definition.knockback_resist, boss.definition.knockback_resist
	])
	if bandit_dx <= 1.0:
		_fail("bandit did not move from knockback")
	if boss_dx >= bandit_dx:
		_fail("boss knockback should be less than bandit (%.2f >= %.2f)" % [boss_dx, bandit_dx])
	if boss.definition.knockback_resist < 0.5:
		_fail("boss knockback_resist too low")
	player.queue_free()
	bandit.queue_free()
	boss.queue_free()
	await get_tree().physics_frame


func _spawn_player(at: Vector2) -> PlayerController:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = at
	player.facing = Vector2.RIGHT
	player.crit_mode = 0
	player.might = 0
	add_child(player)
	return player


func _spawn_dummy(at: Vector2) -> TrainingDummy:
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = at
	add_child(dummy)
	return dummy


func _spawn_enemy(id: String, at: Vector2) -> EnemyController:
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = (load("res://data/enemies/%s.tres" % id) as Resource).duplicate(true) as EnemyDef
	enemy.position = at
	add_child(enemy)
	return enemy


func _tap_heavy(hold_frames: int) -> void:
	Input.action_release("heavy_attack")
	await get_tree().physics_frame
	Input.action_press("heavy_attack")
	for _i in hold_frames:
		await get_tree().physics_frame
	Input.action_release("heavy_attack")


func _hold_heavy(frames: int) -> void:
	Input.action_release("heavy_attack")
	await get_tree().physics_frame
	Input.action_press("heavy_attack")
	for _i in frames:
		await get_tree().physics_frame
	Input.action_release("heavy_attack")


func _wait_hits(dummy: TrainingDummy, count: int, timeout: int) -> bool:
	for _i in timeout:
		if dummy.hits >= count:
			return true
		await get_tree().physics_frame
	return false


func _wait_idle(player: PlayerController) -> void:
	for _i in 180:
		if not player.is_attacking() and not player.is_charging_heavy() and not player.is_dashing() and not Hitstop.frozen():
			var cur: Node = player.state_machine.current
			if cur != null and cur.name == "Idle":
				return
		await get_tree().physics_frame


func _wait_not_dashing(player: PlayerController) -> void:
	for _i in 60:
		if not player.is_dashing():
			return
		await get_tree().physics_frame


func _release_all() -> void:
	Input.action_release("heavy_attack")
	Input.action_release("light_attack")
	Input.action_release("dash")


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	_release_all()
	Hitstop.frames_left = 0
	if _failures.is_empty():
		print("SMOKE HEAVY PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("SMOKE HEAVY FAIL")
	get_tree().quit(1)
