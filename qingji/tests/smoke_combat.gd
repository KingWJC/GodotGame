extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	if Engine.physics_ticks_per_second != 60:
		_fail("physics ticks expected 60 got %d" % Engine.physics_ticks_per_second)
	_release_attack()
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(80, 120)
	player.facing = Vector2.RIGHT
	player.crit_mode = 0
	player.might = 0
	add_child(player)
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.position + Vector2(28, 0)
	add_child(dummy)
	await get_tree().physics_frame

	_assert_no_stamina(player)
	_print_weapons()

	await _assert_one_hit(player, dummy, 0, 30.0, 0.5)
	await _wait_idle(player)
	await _assert_one_hit(player, dummy, 5, 46.0, 1.0)
	await _wait_idle(player)

	dummy.hp = dummy.max_hp
	dummy.hits = 0
	dummy.last_damage = 0.0
	player.might = 0
	player.crit_mode = 0
	for _swing: int in 3:
		await _tap_light()
		if not await _wait_hits(dummy, _swing + 1, 90):
			_fail("combo hit %d did not land, hits=%d" % [_swing + 1, dummy.hits])
			break
	print("COMBO_HITS %d HP %.2f LAST %.2f" % [dummy.hits, dummy.hp, dummy.last_damage])
	if dummy.hits < 3:
		_fail("expected 3 hits got %d" % dummy.hits)
	if dummy.hp >= dummy.max_hp:
		_fail("dummy hp did not drop")

	## 装备投矛后中距可命中（假人再远一点）。
	await _wait_idle(player)
	var spear_w := load("res://data/weapons/spear.tres") as WeaponDef
	player.equip_weapon(spear_w)
	dummy.position = player.position + Vector2(48, 0)
	dummy.hp = dummy.max_hp
	dummy.hits = 0
	dummy.last_damage = 0.0
	player.might = 0
	player.crit_mode = 0
	Hitstop.frames_left = 0
	await _tap_light()
	if not await _wait_hits(dummy, 1, 100):
		_fail("spear mid-range hit did not land")
	else:
		print("SPEAR_HIT %.4f at_dx=48" % dummy.last_damage)
		if absf(dummy.last_damage - 26.0) > 0.6:
			_fail("spear hit damage %.4f want ~26" % dummy.last_damage)
	_finish()


func _assert_one_hit(player: PlayerController, dummy: TrainingDummy, might: int, expected: float, tolerance: float) -> void:
	dummy.hp = dummy.max_hp
	dummy.hits = 0
	dummy.defense = 0.0
	player.might = might
	player.crit_mode = 0
	Hitstop.frames_left = 0
	await _tap_light()
	if not await _wait_hits(dummy, 1, 90):
		_fail("might %d hit did not land" % might)
		return
	print("HIT_MIGHT%d %.4f" % [might, dummy.last_damage])
	if absf(dummy.last_damage - expected) > tolerance:
		_fail("might %d damage %.4f expected %.4f ± %.2f" % [might, dummy.last_damage, expected, tolerance])


func _print_weapons() -> void:
	for id: String in ["sword", "dagger", "axe", "spear"]:
		var weapon := load("res://data/weapons/%s.tres" % id) as WeaponDef
		if weapon == null:
			_fail("weapon missing %s" % id)
			continue
		var d1 := Damage.compute(weapon.base_damage, 0.0, weapon.light_1.motion, 0.0, false)
		var d2 := Damage.compute(weapon.base_damage, 0.0, weapon.light_2.motion, 0.0, false)
		var d3 := Damage.compute(weapon.base_damage, 0.0, weapon.light_3.motion, 0.0, false)
		var frames := weapon.total_light_frames()
		print("WEAPON %s SINGLE %.2f/%.2f/%.2f FRAMES %d+%d+%d=%d HITBOX %.0fx%.0f" % [
			weapon.id,
			d1, d2, d3,
			weapon.light_1.total_frames(),
			weapon.light_2.total_frames(),
			weapon.light_3.total_frames(),
			frames,
			weapon.light_1.hitbox_size.x,
			weapon.light_1.hitbox_size.y,
		])
	## v1.1：投矛应比长剑判定更长、单段伤害约 26。
	var spear := load("res://data/weapons/spear.tres") as WeaponDef
	if spear != null:
		if spear.light_1.hitbox_size.x <= 36.0:
			_fail("spear hitbox not mid-range (%.0f)" % spear.light_1.hitbox_size.x)
		var sd := Damage.compute(spear.base_damage, 0.0, spear.light_1.motion, 0.0, false)
		if absf(sd - 26.0) > 0.5:
			_fail("spear L1 damage %.2f want ~26" % sd)


func _assert_no_stamina(player: PlayerController) -> void:
	if player.get("stamina") != null or player.get("endurance") != null:
		_fail("stamina concept exists on player")
	var source := FileAccess.get_file_as_string("res://scripts/player/player_controller.gd")
	if source.contains("0.03") or source.contains("enemy_def"):
		_fail("damage formula is inside player script")


func _tap_light() -> void:
	Input.action_release("light_attack")
	await get_tree().physics_frame
	Input.action_press("light_attack")
	await get_tree().physics_frame
	Input.action_release("light_attack")


func _wait_hits(dummy: TrainingDummy, count: int, timeout: int) -> bool:
	for _i: int in timeout:
		if dummy.hits >= count:
			return true
		await get_tree().physics_frame
	return false


func _wait_idle(player: PlayerController) -> void:
	for _i: int in 120:
		if not player.is_attacking() and not Hitstop.frozen():
			return
		await get_tree().physics_frame


func _release_attack() -> void:
	Input.action_release("light_attack")


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	_release_attack()
	if _failures.is_empty():
		print("SMOKE COMBAT PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
