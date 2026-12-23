extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	_print_startups()
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2.ZERO
	player.might = 0
	player.crit_mode = 0
	add_child(player)
	await get_tree().physics_frame
	await _check_observe(player)
	await _check_shield(player)
	await _check_bandit(player)
	await _check_archer(player)
	await _check_servant(player)
	await _check_lancer(player)
	await _check_hound(player)
	await _check_thrower(player)
	await _check_captain(player)
	_finish()


func _print_startups() -> void:
	for id: String in ["bandit", "archer", "servant", "shield", "bramble_hound", "spear_militia", "bramble_captain"]:
		var definition := load("res://data/enemies/%s.tres" % id) as EnemyDef
		if definition == null or definition.attack == null:
			_fail("missing def %s" % id)
			continue
		var startup := definition.attack.startup
		if startup < 12:
			_fail("startup too short %s %d" % [id, startup])
		if definition.feint_pause_frames > 0:
			print("STARTUP %s %d+%d=%d" % [id, startup, definition.feint_pause_frames, startup + definition.feint_pause_frames])
		else:
			print("STARTUP %s %d" % [id, startup])


func _check_observe(player: PlayerController) -> void:
	var enemy := _spawn("bandit", Vector2(70, 0), false)
	var saw := false
	for _i: int in 8:
		await get_tree().physics_frame
		if enemy.is_observe_visible():
			saw = true
			break
	var text := enemy.observe_text()
	print("OBSERVE %s" % text.replace("\n", " | "))
	if not saw or not text.contains("荒野流寇") or not text.contains("近战"):
		_fail("observe did not show bandit tag")
	for _i: int in 130:
		await get_tree().physics_frame
	if enemy.is_observe_visible():
		_fail("observe did not time out")
	player.global_position = Vector2(400, 0)
	await get_tree().physics_frame
	player.global_position = Vector2(20, 0)
	var again := false
	for _i: int in 8:
		await get_tree().physics_frame
		if enemy.is_observe_visible():
			again = true
			break
	if not again:
		_fail("observe did not retrigger")
	await _clear(enemy)
	player.global_position = Vector2.ZERO


func _check_shield(player: PlayerController) -> void:
	player.global_position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	player.facing = Vector2.RIGHT
	player.might = 0
	player.crit_mode = 0
	Hitstop.frames_left = 0
	var shield := _spawn("shield", Vector2(28, 0), false)
	shield.facing = Vector2.LEFT
	await _tap_light()
	if not await _wait_until(func() -> bool: return shield.hits_taken >= 1, 50):
		_fail("shield front hit missed")
	else:
		print("SHIELD_FRONT %.4f BLOCKED %s" % [shield.last_damage, str(shield.last_blocked)])
		if absf(shield.last_damage - 9.0) > 0.5:
			_fail("shield front damage %.4f expected 9" % shield.last_damage)
		if not shield.last_blocked:
			_fail("shield front was not blocked")
	await _wait_player_idle(player)
	player.global_position = shield.global_position + Vector2(28, 0)
	player.velocity = Vector2.ZERO
	player.facing = Vector2.LEFT
	shield.facing = Vector2.LEFT
	var hits_before := shield.hits_taken
	await _tap_light()
	if not await _wait_until(func() -> bool: return shield.hits_taken > hits_before, 50):
		_fail("shield back hit missed")
	else:
		print("SHIELD_BACK %.4f BLOCKED %s" % [shield.last_damage, str(shield.last_blocked)])
		if absf(shield.last_damage - 30.0) > 0.5:
			_fail("shield back damage %.4f expected 30" % shield.last_damage)
		if shield.last_blocked:
			_fail("shield back was blocked")
	await _wait_player_idle(player)
	await _clear(shield)


func _check_bandit(player: PlayerController) -> void:
	_reset_player(player)
	var before := player.hits_taken
	var bandit := _spawn("bandit", Vector2(160, 0), true)
	var ok := await _wait_until(func() -> bool: return bandit.swing_count >= 1 and player.hits_taken > before, 260)
	print("BANDIT swings %d player_hits %d" % [bandit.swing_count, player.hits_taken - before])
	if not ok:
		_fail("bandit did not land a chase slash")
	await _clear(bandit)


func _check_archer(player: PlayerController) -> void:
	_reset_player(player)
	var archer := _spawn("archer", Vector2(320, 0), true)
	var ok := await _wait_until(func() -> bool: return archer.shot_count >= 1, 320)
	print("ARCHER shots %d distance %.2f" % [archer.shot_count, archer.shot_distance])
	if not ok:
		_fail("archer did not shoot")
	elif archer.shot_distance < 150.0 or archer.shot_distance > 220.0:
		_fail("archer shot distance %.2f not near 180" % archer.shot_distance)
	await _clear(archer)


func _check_servant(player: PlayerController) -> void:
	_reset_player(player)
	var servant := _spawn("servant", Vector2(32, 0), true)
	if not await _wait_until(func() -> bool: return servant.feint_done, 180):
		_fail("servant feint did not trigger")
	else:
		print("SERVANT_FEINT 1")
	var kills_before := Events.kill_count
	var hits_before := player.hits_taken
	servant.receive_hit(1000.0, 0.0, Vector2.ZERO)
	if not await _wait_until(func() -> bool: return player.hits_taken > hits_before, 70):
		_fail("servant explosion did not hurt the player")
	else:
		print("SERVANT_BLAST %.4f" % player.last_damage_taken)
		if absf(player.last_damage_taken - 10.0) > 0.5:
			_fail("servant blast damage %.4f expected 10" % player.last_damage_taken)
	if Events.kill_count <= kills_before:
		_fail("enemy_died did not increase kill count")
	if is_instance_valid(servant):
		await _clear(servant)
	else:
		get_tree().call_group("enemy_projectile", "queue_free")
		await get_tree().physics_frame


func _check_lancer(player: PlayerController) -> void:
	_reset_player(player)
	var lancer := _spawn("lancer", Vector2(40, 0), true)
	var ok := await _wait_until(func() -> bool: return lancer.thrusts_done >= 3 and lancer.retreated, 420)
	print("LANCER thrusts %d retreated %s" % [lancer.thrusts_done, str(lancer.retreated)])
	if not ok:
		_fail("lancer did not finish triple thrust and retreat")
	await _clear(lancer)


func _check_hound(player: PlayerController) -> void:
	_reset_player(player)
	var before := player.hits_taken
	var hound := _spawn("bramble_hound", Vector2(140, 0), true)
	var ok := await _wait_until(func() -> bool: return hound.swing_count >= 1, 300)
	print("HOUND swings %d player_hits %d" % [hound.swing_count, player.hits_taken - before])
	if not ok:
		_fail("hound did not leap-attack")
	await _clear(hound)


func _check_thrower(player: PlayerController) -> void:
	_reset_player(player)
	var thrower := _spawn("spear_militia", Vector2(300, 0), true)
	var ok := await _wait_until(func() -> bool: return thrower.shot_count >= 1, 360)
	print("THROWER spears %d" % thrower.shot_count)
	if not ok:
		_fail("thrower did not throw spear")
	await _clear(thrower)


func _check_captain(player: PlayerController) -> void:
	_reset_player(player)
	var captain := _spawn("bramble_captain", Vector2(60, 0), true)
	## 压血触发召唤
	captain.hp = captain.definition.max_hp * 0.5
	var ok := await _wait_until(func() -> bool: return captain.swing_count >= 1 or captain.get("_captain_summoned"), 360)
	print("CAPTAIN swings %d summoned %s" % [captain.swing_count, str(captain.get("_captain_summoned"))])
	if not ok:
		_fail("captain did not act")
	## 清理召唤物
	for n in get_tree().get_nodes_in_group("enemies"):
		if n != captain and is_instance_valid(n):
			n.queue_free()
	await _clear(captain)


func _spawn(id: String, at: Vector2, ai: bool) -> EnemyController:
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = load("res://data/enemies/%s.tres" % id) as EnemyDef
	enemy.ai_enabled = ai
	enemy.position = at
	add_child(enemy)
	return enemy


func _clear(enemy: Variant) -> void:
	if is_instance_valid(enemy) and enemy is Node:
		(enemy as Node).queue_free()
	get_tree().call_group("enemy_projectile", "queue_free")
	await get_tree().physics_frame


func _reset_player(player: PlayerController) -> void:
	player.global_position = Vector2.ZERO
	player.velocity = Vector2.ZERO
	player.facing = Vector2.RIGHT
	Hitstop.frames_left = 0
	await _wait_player_idle(player)


func _tap_light() -> void:
	Input.action_release("light_attack")
	await get_tree().physics_frame
	Input.action_press("light_attack")
	await get_tree().physics_frame
	Input.action_release("light_attack")


func _wait_player_idle(player: PlayerController) -> void:
	for _i: int in 80:
		if not player.is_attacking() and not Hitstop.frozen():
			return
		await get_tree().physics_frame


func _wait_until(predicate: Callable, timeout: int) -> bool:
	for _i: int in timeout:
		if predicate.call():
			return true
		await get_tree().physics_frame
	return false


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	Input.action_release("light_attack")
	if _failures.is_empty():
		print("SMOKE ENEMIES PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
