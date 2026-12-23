extends Node

var _failures: PackedStringArray = PackedStringArray()
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	_capture_meta()
	_check_seed_and_reward()
	await _check_combo_and_dash()
	await _check_shield()
	await _check_might_changes_damage()
	_check_pity()
	_check_phase2()
	_check_meta()
	await _check_rooms()
	_restore_meta()
	_release_inputs()
	get_tree().paused = false
	Run.end_run()
	if _failures.is_empty():
		print("ACCEPT PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("ACCEPT FAIL")
	get_tree().quit(1)


func _check_seed_and_reward() -> void:
	Run.start_run(42)
	var map_a := Run.map_canonical()
	var before := _failures.size()
	var cards_a := _roll_cards()
	if _failures.size() != before:
		return
	Run.start_run(42)
	var map_b := Run.map_canonical()
	for _kill in 5:
		Run._on_enemy_died("bandit")
	var cards_b := _roll_cards()
	if _failures.size() != before:
		return
	Run.start_run(99)
	var map_c := Run.map_canonical()
	if map_a != map_b or cards_a != cards_b:
		_fail("seed", "same seed map or rewards diverged")
		return
	if map_a == map_c:
		_fail("seed", "different seed produced the same map")
		return
	print("CHECK seed PASS")
	print("CHECK reward PASS")


func _roll_cards() -> String:
	var lines: PackedStringArray = []
	for _i in 5:
		Run.offer_standard_reward()
		if not get_tree().paused or not Run.reward_open:
			_fail("reward", "three-choice did not pause")
			return ""
		lines.append(_card_line(Run.reward_cards))
		Run.choose_reward(0)
		if get_tree().paused or Run.reward_open:
			_fail("reward", "reward stayed paused")
			return ""
	return "\n".join(lines)


func _card_line(cards: Array) -> String:
	var parts: PackedStringArray = []
	for card in cards:
		parts.append(str(card))
	return "|".join(parts)


func _check_combo_and_dash() -> void:
	Run.end_run()
	var player := _make_player(Vector2(120, 180))
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.position + Vector2(28, 0)
	add_child(dummy)
	await get_tree().physics_frame
	if player.charges != 2:
		_fail("dash", "expected 2 charges, got %d" % player.charges)
	for swing in 3:
		await _tap("light_attack")
		if not await _wait(func() -> bool: return dummy.hits >= swing + 1, 90):
			_fail("combo", "hit %d missed" % (swing + 1))
			return
	if not player.is_attacking():
		_fail("combo", "combo ended before dash could be buffered")
		return
	Input.action_press("move_right")
	await _tap("dash")
	if not await _wait(func() -> bool: return player.is_dashing(), 20):
		_fail("combo", "dash input during recovery was dropped")
		return
	if player.charges != 1:
		_fail("dash", "first dash left %d charges" % player.charges)
	if not player.invulnerable:
		_fail("dash", "dash was not invulnerable")
	var invuln_frames := player.config.frames_at_60(player.config.dash_invuln_seconds)
	if invuln_frames != 8 or not is_equal_approx(player.config.dash_invuln_seconds, 0.14):
		_fail("dash", "invuln is %d frames / %.2fs" % [invuln_frames, player.config.dash_invuln_seconds])
	var start_x := player.global_position.x
	if not await _wait(func() -> bool: return not player.is_dashing(), 30):
		_fail("dash", "first dash did not finish")
		return
	var blocker := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	blocker.definition = load("res://data/enemies/bandit.tres")
	blocker.ai_enabled = false
	blocker.position = player.global_position + Vector2(28, 0)
	add_child(blocker)
	await get_tree().physics_frame
	var before := player.global_position.x
	Input.action_press("move_right")
	await _tap("dash")
	if not await _wait(func() -> bool: return not player.is_dashing() and player.charges == 0, 30):
		_fail("dash", "second dash did not spend the last charge")
	elif player.global_position.x < before + 60.0:
		_fail("dash", "dash did not pass the enemy, dx=%.1f" % (player.global_position.x - before))
	else:
		print("CHECK combo PASS")
		print("CHECK dash PASS")
	Input.action_release("move_right")
	dummy.queue_free()
	blocker.queue_free()
	player.queue_free()
	if start_x < 0.0:
		_fail("dash", "player left the room")


func _check_shield() -> void:
	Run.end_run()
	var player := _make_player(Vector2(80, 180))
	player.might = 0
	player.crit_mode = 0
	var shield := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	shield.definition = load("res://data/enemies/shield.tres")
	shield.ai_enabled = false
	shield.position = player.position + Vector2(28, 0)
	shield.facing = Vector2.LEFT
	add_child(shield)
	await get_tree().physics_frame
	await _tap("light_attack")
	if not await _wait(func() -> bool: return shield.hits_taken >= 1, 40):
		_fail("shield", "front hit missed")
		return
	var front := shield.last_damage
	await _wait(func() -> bool: return not player.is_attacking(), 80)
	player.global_position = shield.global_position + Vector2(28, 0)
	player.facing = Vector2.LEFT
	shield.facing = Vector2.LEFT
	var hits_before := shield.hits_taken
	await _tap("light_attack")
	if not await _wait(func() -> bool: return shield.hits_taken > hits_before, 40):
		_fail("shield", "back hit missed")
		return
	print("SHIELD_FRONT %.4f SHIELD_BACK %.4f" % [front, shield.last_damage])
	if absf(front - 9.0) > 0.5 or absf(shield.last_damage - 30.0) > 0.5:
		_fail("shield", "expected front 9 and back 30")
		return
	print("CHECK shield PASS")
	player.queue_free()
	shield.queue_free()


func _check_might_changes_damage() -> void:
	Run.end_run()
	var player := _make_player(Vector2(80, 40))
	player.might = 0
	player.crit_mode = 0
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.position + Vector2(28, 0)
	add_child(dummy)
	await get_tree().physics_frame
	await _tap("light_attack")
	if not await _wait(func() -> bool: return dummy.hits >= 1, 40):
		_fail("damage", "base hit missed")
		return
	var base := dummy.last_damage
	await _wait(func() -> bool: return not player.is_attacking(), 80)
	Run.add_stat("might", 2)
	dummy.hp = dummy.max_hp
	dummy.hits = 0
	await _tap("light_attack")
	if not await _wait(func() -> bool: return dummy.hits >= 1, 40):
		_fail("damage", "might hit missed")
		return
	print("DAMAGE_BASE %.2f DAMAGE_MIGHT2 %.2f" % [base, dummy.last_damage])
	if dummy.last_damage <= base + 1.0:
		_fail("damage", "might did not change the next hit")
		return
	print("CHECK damage PASS")
	player.queue_free()
	dummy.queue_free()


func _check_pity() -> void:
	Run.start_run(1)
	var rarities: PackedStringArray = []
	for _i in 8:
		rarities.append(Run.next_relic_rarity(1))
	var text := ",".join(rarities)
	print("PITY %s" % text)
	if text != "common,common,common,common,common,common,common,epic":
		_fail("pity", text)
		return
	if Run.pity != 0:
		_fail("pity", "pity did not reset, left %d" % Run.pity)
		return
	print("CHECK pity PASS")


func _check_phase2() -> void:
	var boss := (load("res://scenes/enemies/boss.tscn") as PackedScene).instantiate() as BossController
	boss.ai_enabled = false
	boss.position = Vector2(400, 400)
	add_child(boss)
	var half := boss.definition.max_hp * 0.5
	boss.receive_hit(half, 0.0, Vector2.LEFT)
	print("PHASE2 %s at %.0f/%.0f" % [str(boss.phase2), boss.phase2_hp, boss.definition.max_hp])
	if not boss.phase2 or absf(boss.phase2_hp - half) > 0.1:
		_fail("phase2", "boss did not enter phase 2 at half hp")
		return
	print("CHECK phase2 PASS")
	boss.queue_free()


func _check_meta() -> void:
	Meta.wipe_memory()
	Meta.sigil = 800
	if not Meta.save():
		_fail("meta", "save failed")
		return
	Meta.sigil = 3
	if not Meta.load_save() or Meta.sigil != 800:
		_fail("meta", "load did not restore sigil")
		return
	if not Meta.try_purchase("dagger"):
		_fail("meta", "dagger purchase failed")
		return
	Meta.wipe_memory()
	if not Meta.load_save() or not Meta.is_unlocked("dagger"):
		_fail("meta", "unlock did not survive reload")
		return
	var file := FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
	file.store_string("NOT_JSON")
	file.close()
	if not Meta.load_save() or not Meta.loaded_from_backup or Meta.is_unlocked("dagger"):
		_fail("meta", "bak fallback missed")
		return
	var corrupt := FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("NOT_JSON")
	corrupt.close()
	Meta.save()
	if Meta._read_payload(Meta.BAK_PATH).is_empty():
		_fail("meta", "saving over a corrupt main overwrote the bak")
		return
	print("CHECK meta PASS")


func _check_rooms() -> void:
	Run.start_run(1)
	var room := (load("res://scenes/rooms/room_elite.tscn") as PackedScene).instantiate()
	add_child(room)
	await get_tree().physics_frame
	var lancer_hp := 0.0
	var count := 0
	for child in room.get_children():
		if child is EnemyController:
			count += 1
			if (child as EnemyController).definition.id == "lancer":
				lancer_hp = (child as EnemyController).definition.max_hp
	var walls := room.get_node("Walls") as TileMapLayer
	print("ELITE_ROOM enemies %d lancer_hp %.0f walls %d" % [count, lancer_hp, walls.get_used_cells().size()])
	if count != 3 or not is_equal_approx(lancer_hp, 280.0) or walls.get_used_cells().is_empty():
		_fail("rooms", "elite room stock or walls wrong")
	else:
		print("CHECK rooms PASS")
	room.queue_free()
	Run.end_run()


func _make_player(at: Vector2) -> PlayerController:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = at
	player.facing = Vector2.RIGHT
	player.crit_mode = 0
	add_child(player)
	return player


func _tap(action: String) -> void:
	Input.action_release(action)
	await get_tree().physics_frame
	Input.action_press(action)
	await get_tree().physics_frame
	Input.action_release(action)


func _wait(predicate: Callable, timeout: int) -> bool:
	for _i in timeout:
		if predicate.call():
			return true
		await get_tree().physics_frame
	return false


func _release_inputs() -> void:
	for action in ["light_attack", "dash", "move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)


func _capture_meta() -> void:
	_had_main = FileAccess.file_exists(Meta.SAVE_PATH)
	_had_bak = FileAccess.file_exists(Meta.BAK_PATH)
	if _had_main:
		_saved_main = FileAccess.get_file_as_string(Meta.SAVE_PATH)
	if _had_bak:
		_saved_bak = FileAccess.get_file_as_string(Meta.BAK_PATH)


func _restore_meta() -> void:
	_write_meta(Meta.SAVE_PATH, _saved_main, _had_main)
	_write_meta(Meta.BAK_PATH, _saved_bak, _had_bak)
	Meta.load_save()


func _write_meta(path: String, contents: String, existed: bool) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if not existed:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(contents)
	file.close()


func _fail(check: String, message: String) -> void:
	_failures.append("CHECK %s FAIL %s" % [check, message])
