extends Node

const SkillFx = preload("res://scripts/combat/skill_fx.gd")

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	SkillFx.reset_pools()
	HitFeel.reset_pools()
	Hitstop.frames_left = 0
	await _assert_skills()
	await _assert_guard_reflect()
	await _assert_limit_breaks()
	await _assert_pool_and_rooms()
	_finish()


func _assert_skills() -> void:
	Run.end_run()
	Run.start_run(77)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().physics_frame
	var player := Run.bound_player()
	if player == null:
		_fail("no bound player")
		return
	player.facing = Vector2.RIGHT
	var start := player.global_position
	var ids: Array[String] = ["sk_thrust", "sk_whirl", "sk_guard", "sk_shot", "sk_roar", "sk_blink"]
	for skill_id: String in ids:
		Run.grant_skill(skill_id, 0)
		Run.skill_cd_frames[0] = 0
		var def := load("res://data/skills/%s.tres" % skill_id) as SkillDef
		var before := player.global_position
		if not Run.try_cast(0):
			_fail("try_cast failed %s" % skill_id)
			continue
		var cd := Run.skill_cooldown_seconds(0)
		print("SKILL %s cd=%.1f dash=%.0f radius=%.0f dmg=%.0f dur=%.2f" % [
			skill_id, cd, def.dash_distance, def.radius, def.damage, def.duration_seconds
		])
		if absf(cd - def.cooldown_seconds) > 0.05:
			_fail("%s cd %.2f != %.2f" % [skill_id, cd, def.cooldown_seconds])
		match skill_id:
			"sk_thrust":
				var moved := before.distance_to(player.global_position)
				if absf(moved - 120.0) > 1.0:
					_fail("thrust move %.2f != 120" % moved)
				if get_tree().get_nodes_in_group("skill_fx").is_empty() and SkillFx.live_count() <= 0 and SkillFx.pool_size() <= 0:
					_fail("thrust left no skill fx")
			"sk_whirl":
				if def.radius < 80.0:
					_fail("whirl radius too small")
			"sk_guard":
				if Run.guard_frames <= 0:
					_fail("guard_frames not armed")
				## 现网 duration_seconds 写在 tres；与 13 的 2s 若不一致以 tres/旧契约为准。
				var expect_g := roundi(def.duration_seconds * 60.0)
				if abs(Run.guard_frames - expect_g) > 1:
					_fail("guard frames %d != %d" % [Run.guard_frames, expect_g])
			"sk_shot":
				await get_tree().physics_frame
				var found_shot := false
				for n2 in get_tree().get_nodes_in_group("skill_fx"):
					var scr: Script = n2.get_script()
					if scr != null and str(scr.resource_path).ends_with("skill_shot.gd"):
						found_shot = true
						break
				if not found_shot and SkillFx.pool_size() <= 0 and get_tree().get_nodes_in_group("skill_fx").is_empty():
					_fail("shot left no fx")
			"sk_roar":
				var expect_r := roundi(def.duration_seconds * 60.0)
				if abs(Run.roar_frames - expect_r) > 1:
					_fail("roar frames %d != %d" % [Run.roar_frames, expect_r])
			"sk_blink":
				var blink_moved := before.distance_to(player.global_position)
				if absf(blink_moved - 140.0) > 1.0:
					_fail("blink move %.2f != 140" % blink_moved)
				var expect_i := roundi(def.duration_seconds * 60.0)
				if player.invuln_frames_left < expect_i - 2:
					_fail("blink invuln %d < %d" % [player.invuln_frames_left, expect_i])
		## 清 CD 以便下一个；位移复位。
		Run.skill_cd_frames[0] = 0
		player.global_position = start
		await get_tree().physics_frame
	run.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_guard_reflect() -> void:
	Run.end_run()
	Run.start_run(88)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(200, 180)
	player.hp = 200.0
	player.max_hp = 200.0
	add_child(player)
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = (load("res://data/enemies/bandit.tres") as Resource).duplicate(true) as EnemyDef
	enemy.ai_enabled = false
	enemy.hp = 5000.0
	enemy.position = player.position + Vector2(40, 0)
	add_child(enemy)
	await get_tree().physics_frame
	Run.guard_frames = 120
	var hp_e0 := enemy.hp
	var hp_p0 := player.hp
	player.receive_hit(40.0, 0.0, Vector2.LEFT, enemy)
	var taken := hp_p0 - player.hp
	var reflected := hp_e0 - enemy.hp
	print("REFLECT taken=%.2f reflected=%.2f" % [taken, reflected])
	if absf(taken - 20.0) > 0.05:
		_fail("guard should halve 40 -> 20, got %.2f" % taken)
	if absf(reflected - 20.0) > 0.05:
		_fail("guard reflect 50%% of 40 -> 20, got %.2f" % reflected)
	## 无来源不反弹。
	hp_e0 = enemy.hp
	player.receive_hit(10.0, 0.0, Vector2.LEFT, null)
	if not is_equal_approx(enemy.hp, hp_e0):
		_fail("reflect without source should not hit enemy")
	player.queue_free()
	enemy.queue_free()
	Run.end_run()
	await get_tree().physics_frame


func _assert_limit_breaks() -> void:
	for wid: String in ["sword", "dagger", "axe"]:
		Run.end_run()
		Run.start_run(91)
		var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
		player.position = Vector2(180, 160)
		player.weapon = load("res://data/weapons/%s.tres" % wid) as WeaponDef
		player.might = 0
		player.crit_mode = 0
		add_child(player)
		var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
		dummy.position = player.position + Vector2(20, 0)
		dummy.hp = 9999.0
		dummy.max_hp = 9999.0
		dummy.add_to_group("enemies")
		add_child(dummy)
		await get_tree().physics_frame
		player.add_to_group("run_player")
		Run.resolve = 100
		Run.might = 0
		var attack := player.weapon.limit_break
		var expected := Damage.compute(player.weapon.base_damage, 0.0, attack.motion, 0.0, false)
		if not Run.try_limit_break():
			_fail("limit break failed for %s" % wid)
			player.queue_free()
			dummy.queue_free()
			continue
		if Run.resolve != 0:
			_fail("%s limit did not spend resolve" % wid)
		print("LIMIT %s expected=%.2f resolve=%d hits=%d last=%.2f" % [
			wid, expected, Run.resolve, dummy.hits, dummy.last_damage
		])
		if dummy.hits < 1:
			_fail("%s limit missed dummy" % wid)
		elif absf(dummy.last_damage - expected) > 0.05:
			_fail("%s limit damage %.2f != %.2f" % [wid, dummy.last_damage, expected])
		player.queue_free()
		dummy.queue_free()
		Run.end_run()
		await get_tree().physics_frame


func _assert_pool_and_rooms() -> void:
	SkillFx.reset_pools()
	Run.end_run()
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	Run.grant_skill("sk_whirl", 0)
	for i in 20:
		Run.skill_cd_frames[0] = 0
		Run.try_cast(0)
		await get_tree().physics_frame
	for _w in 40:
		await get_tree().physics_frame
	var pool_mid: int = SkillFx.pool_size()
	for i in 10:
		Run.skill_cd_frames[0] = 0
		Run.try_cast(0)
		await get_tree().physics_frame
	for _w2 in 40:
		await get_tree().physics_frame
	if SkillFx.pool_size() > pool_mid + 4:
		_fail("skill fx pool grew %d -> %d" % [pool_mid, SkillFx.pool_size()])
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var paths: Array[String] = [
		"res://scenes/rooms/room_arena.tscn",
		"res://scenes/rooms/room_corridor.tscn",
		"res://scenes/rooms/room_pillars.tscn",
		"res://scenes/rooms/room_elite.tscn",
		"res://scenes/rooms/room_arena.tscn",
		"res://scenes/rooms/room_corridor.tscn",
		"res://scenes/rooms/room_pillars.tscn",
		"res://scenes/rooms/room_elite.tscn",
		"res://scenes/rooms/room_arena.tscn",
		"res://scenes/rooms/room_corridor.tscn",
	]
	for path: String in paths:
		await Run.change_room(path)
		SkillFx.reset_pools()
		HitFeel.reset_pools()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("SKILL_ORPHANS %d pool=%d" % [orphans, SkillFx.pool_size()])
	if orphans != 0:
		_fail("skill room switches left %d orphans" % orphans)
	run.queue_free()
	Run.end_run()


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	Hitstop.frames_left = 0
	if _failures.is_empty():
		print("SMOKE SKILLS PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("SMOKE SKILLS FAIL")
	get_tree().quit(1)
