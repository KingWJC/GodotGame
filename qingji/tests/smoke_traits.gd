extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	Hitstop.frames_left = 0
	_assert_defs()
	await _assert_crit()
	await _assert_ember()
	await _assert_relics()
	await _assert_reward_card()
	_assert_map_seed()
	_finish()


func _assert_defs() -> void:
	for rid: String in ["relic_leech", "relic_ember", "relic_plume", "relic_rage", "relic_thorns", "relic_eye", "relic_echo", "relic_greed"]:
		var def := load("res://data/relics/%s.tres" % rid) as RelicDef
		if def == null or def.icon == null or def.description == "" or def.short_effect == "":
			_fail("%s missing icon/description" % rid)
	for wid: String in ["sword", "dagger", "axe"]:
		var wpn := load("res://data/weapons/%s.tres" % wid) as WeaponDef
		if wpn == null or wpn.icon == null or wpn.short_effect == "":
			_fail("%s missing icon/short_effect" % wid)
	var dagger := load("res://data/weapons/dagger.tres") as WeaponDef
	if absf(dagger.crit_chance_bonus - 0.05) > 0.0001:
		_fail("dagger crit bonus changed")


func _assert_crit() -> void:
	## 同 seed 两次掷骰序列一致。
	var seq_a := _crit_sequence(4242, 40)
	var seq_b := _crit_sequence(4242, 40)
	if seq_a != seq_b:
		_fail("crit sequence not deterministic for same seed")
	var hit_n := 0
	for ch in seq_a:
		if ch == "1":
			hit_n += 1
	print("CRIT_SEQ_OK seed=4242 len=%d hits=%d" % [seq_a.length(), hit_n])

	var player := _spawn_player()
	player.crit_mode = 1
	player.weapon = load("res://data/weapons/sword.tres") as WeaponDef
	Run.end_run()
	Run.start_run(1)
	player.add_to_group("run_player")
	if not Run.roll_player_crit(player):
		_fail("crit_mode 1 must crit")
	player.crit_mode = 0
	if Run.roll_player_crit(player):
		_fail("crit_mode 0 must not crit")

	## 双匕 +5%、猎手之眼 +10%。
	player.weapon = load("res://data/weapons/dagger.tres") as WeaponDef
	Run.end_run()
	Run.start_run(2)
	var base_chance := Run.player_crit_chance(player.weapon)
	if absf(base_chance - 0.10) > 0.0001:
		_fail("dagger crit chance %.3f != 0.10" % base_chance)
	Run.add_relic("relic_eye")
	Run.add_relic("relic_eye")
	var eye_chance := Run.player_crit_chance(player.weapon)
	if absf(eye_chance - 0.30) > 0.0001:
		_fail("eye stacks chance %.3f != 0.30" % eye_chance)
	print("CRIT_CHANCE dagger=%.2f eye2=%.2f" % [base_chance, eye_chance])

	## 强制暴击伤害。
	var dummy := _spawn_dummy(player.global_position + Vector2(28, 0))
	player.crit_mode = 1
	player.might = 0
	player.weapon = load("res://data/weapons/sword.tres") as WeaponDef
	Hitstop.frames_left = 0
	await _tap_light(player)
	if not await _wait_hits(dummy, 1, 90):
		_fail("crit hit did not land")
	else:
		var expected := Damage.compute(30.0, 0.0, 1.0, 0.0, true)
		print("CRIT_HIT %.2f expected %.2f" % [dummy.last_damage, expected])
		if absf(dummy.last_damage - expected) > 0.05:
			_fail("crit damage %.2f != %.2f" % [dummy.last_damage, expected])
	player.queue_free()
	dummy.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _crit_sequence(seed_v: int, n: int) -> String:
	Run.end_run()
	Run.start_run(seed_v)
	var chance := Damage.player_crit_chance(0.0, 0)
	var bits := ""
	for _i in n:
		bits += "1" if Damage.roll_crit(2, chance, Run.combat_rng()) else "0"
	Run.end_run()
	return bits


func _assert_ember() -> void:
	Run.end_run()
	Run.start_run(9)
	var player := _spawn_player()
	player.add_to_group("run_player")
	player.crit_mode = 0
	Run.add_relic("relic_ember")
	Run.add_relic("relic_ember") ## 2 层 → 每跳 6，三跳 18
	var stacks := Run.relic_stacks("relic_ember")
	var dummy := _spawn_dummy(player.global_position + Vector2(28, 0))
	var hits_before := dummy.hits
	dummy.receive_hit(1.0, 0.0, Vector2.RIGHT, false)
	Run.apply_ember_on_hit(dummy)
	## 180 帧应跳 3 次。
	for _i in 180:
		await get_tree().physics_frame
	var dealt := dummy.burn_total_dealt
	var expect := 9.0 * float(stacks)
	print("EMBER stacks=%d dealt=%.2f expect=%.2f hits=%d" % [stacks, dealt, expect, dummy.hits])
	if absf(dealt - expect) > 1.0:
		_fail("ember damage %.2f != %.2f ±1" % [dealt, expect])
	## 灼烧不得增加命中次数（除首次 receive_hit）。
	if dummy.hits != hits_before + 1:
		_fail("burn recursed into hits (%d)" % dummy.hits)
	player.queue_free()
	dummy.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_relics() -> void:
	Run.end_run()
	Run.start_run(11)
	var player := _spawn_player()
	player.add_to_group("run_player")
	player.hp = 100.0
	player.max_hp = 250.0
	player.crit_mode = 0

	## 吸血棘
	Run.add_relic("relic_leech")
	var hp0 := player.hp
	Events.enemy_died.emit("bandit")
	await get_tree().physics_frame
	if player.hp < hp0 + 2.9:
		_fail("leech did not heal")
	print("LEECH heal %.2f" % (player.hp - hp0))

	## 轻羽
	Run.add_relic("relic_plume")
	if player.max_dash_charges() < 3:
		_fail("plume max charges %d < 3" % player.max_dash_charges())
	print("PLUME max_charges=%d" % player.max_dash_charges())

	## 暴怒
	Run.add_relic("relic_rage")
	Run.resolve = 0
	Run.add_resolve(10)
	if Run.resolve != 15:
		_fail("rage resolve %d != 15" % Run.resolve)
	if Run.rage_pulse_frames <= 0:
		_fail("rage pulse not armed")
	print("RAGE resolve=%d pulse=%d" % [Run.resolve, Run.rage_pulse_frames])

	## 贪婪
	Run.add_relic("relic_greed")
	var sig0 := Run.sigils
	Run.add_sigils(10)
	if Run.sigils != sig0 + 13:
		_fail("greed sigils %d != %d" % [Run.sigils, sig0 + 13])
	if Run.greed_flash_frames <= 0:
		_fail("greed flash not armed")
	print("GREED sigils=%d flash=%d" % [Run.sigils, Run.greed_flash_frames])

	## 荆棘甲
	Run.add_relic("relic_thorns")
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = (load("res://data/enemies/bandit.tres") as Resource).duplicate(true) as EnemyDef
	enemy.ai_enabled = false
	enemy.hp = 5000.0
	enemy.position = player.global_position + Vector2(20, 0)
	add_child(enemy)
	await get_tree().physics_frame
	var ehp0 := enemy.hp
	player.receive_hit(5.0, 0.0, Vector2.LEFT)
	await get_tree().physics_frame
	if enemy.hp >= ehp0:
		_fail("thorns did not damage enemy")
	print("THORNS dealt %.2f" % (ehp0 - enemy.hp))

	## 回响：第三段倍率
	Run.add_relic("relic_echo")
	player.attack_combo_index = 2
	var mult := Run.outgoing_damage_multiplier()
	if mult < 1.29:
		_fail("echo mult %.3f" % mult)
	print("ECHO mult=%.3f" % mult)

	enemy.queue_free()
	player.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_reward_card() -> void:
	Run.end_run()
	Run.start_run(13)
	Run.offer_reward([
		{"kind": "relic", "relic_id": "relic_ember", "title": "余烬", "rarity": "common"},
		{"kind": "stat", "stat": "might", "amount": 2, "title": "劲力 +2"},
		{"kind": "skill", "skill_id": "sk_whirl", "title": "旋斩"},
	])
	await get_tree().physics_frame
	if not Run.reward_open:
		_fail("reward did not open")
	var found := get_tree().root.find_child("Card0", true, false) != null
	if not found:
		## OverlayHost 可能挂在 CanvasLayer 下
		for child in get_tree().root.get_children():
			if child is Node and (child as Node).find_child("Card0", true, false) != null:
				found = true
				break
	if not found:
		_fail("reward cards missing")
	Run.choose_reward(0)
	await get_tree().physics_frame
	print("REWARD_CARD ok")
	Run.end_run()


func _assert_map_seed() -> void:
	Run.end_run()
	Run.start_run(42)
	var h := Run.map_hash()
	print("MAP_HASH 42 %d" % h)
	## H4 区域图语义：同 seed 稳定即可（绝对值随生成器演进更新）。
	Run.start_run(42)
	if h != Run.map_hash():
		_fail("map hash unstable %d" % h)
	Run.end_run()


func _spawn_player() -> PlayerController:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(120, 160)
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


func _tap_light(_player: PlayerController) -> void:
	Input.action_release("light_attack")
	await get_tree().physics_frame
	Input.action_press("light_attack")
	await get_tree().physics_frame
	Input.action_release("light_attack")


func _wait_hits(dummy: TrainingDummy, count: int, timeout: int) -> bool:
	for _i in timeout:
		if dummy.hits >= count:
			return true
		await get_tree().physics_frame
	return false


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	Input.action_release("light_attack")
	Hitstop.frames_left = 0
	if _failures.is_empty():
		print("SMOKE TRAITS PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("SMOKE TRAITS FAIL")
	get_tree().quit(1)
