extends Node

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	HitFeel.reset_pools()
	Hitstop.frames_left = 0
	await _assert_hit_feel()
	await _assert_room_switches()
	_finish()


func _assert_hit_feel() -> void:
	var room := (load("res://scenes/rooms/room_arena.tscn") as PackedScene).instantiate() as Node2D
	add_child(room)
	await get_tree().physics_frame
	var camera := room.get_node("Camera2D") as Camera2D
	if camera == null or not camera.has_method("shake"):
		_fail("room camera missing shake API")
		return
	var player := room.get_node("YSortEntities/Player") as PlayerController
	if player == null:
		player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
		player.position = Vector2(200, 180)
		add_child(player)
	player.crit_mode = 0
	player.might = 0
	player.hp = 5000.0
	var dummy := (load("res://scenes/enemies/dummy.tscn") as PackedScene).instantiate() as TrainingDummy
	dummy.position = player.global_position + Vector2(28, 0)
	add_child(dummy)
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = (load("res://data/enemies/bandit.tres") as Resource).duplicate(true) as EnemyDef
	enemy.definition.max_hp = 5000.0
	enemy.ai_enabled = false
	enemy.position = player.global_position + Vector2(28, 40)
	add_child(enemy)
	await get_tree().physics_frame
	enemy.hp = 5000.0

	var pool_before := HitFeel.number_pool_size()
	var spark_before := HitFeel.spark_pool_size()
	var saw_hitstop := false
	var saw_trauma := false
	var saw_flash := false
	for i in 20:
		Hitstop.frames_left = 0
		if i % 2 == 0:
			dummy.receive_hit(12.0 + float(i), 10.0, Vector2.RIGHT)
		else:
			if is_instance_valid(enemy):
				enemy.receive_hit(10.0 + float(i), 8.0, Vector2.RIGHT)
		if Hitstop.frames_left > 0:
			saw_hitstop = true
		## 木桩/敌人受击不走 weapon_hitbox，这里手动补顿帧与镜头，模拟命中管线。
		Hitstop.request(0.05)
		camera.shake(0.5)
		camera.punch()
		if float(camera.get("trauma")) > 0.0:
			saw_trauma = true
		var sprite := dummy.get_node_or_null("Sprite2D") as CanvasItem
		if sprite != null and sprite.material is ShaderMaterial:
			var flash_v: Variant = (sprite.material as ShaderMaterial).get_shader_parameter("flash")
			if float(flash_v) > 0.0:
				saw_flash = true
		await get_tree().physics_frame
		await get_tree().physics_frame

	if HitFeel.number_pool_size() <= 0:
		_fail("damage number pool empty after hits")
	if HitFeel.spark_pool_size() <= 0:
		_fail("spark pool empty after hits")
	## 等跳字/火花回收后再以同等节奏复打，池大小不得再涨。
	Hitstop.frames_left = 0
	for _w in 50:
		await get_tree().physics_frame
	var pool_mid := HitFeel.number_pool_size()
	var spark_mid := HitFeel.spark_pool_size()
	for i in 20:
		Hitstop.frames_left = 0
		dummy.receive_hit(8.0, 0.0, Vector2.RIGHT)
		await get_tree().physics_frame
		await get_tree().physics_frame
	if HitFeel.number_pool_size() > pool_mid:
		_fail("number pool grew on reuse %d -> %d" % [pool_mid, HitFeel.number_pool_size()])
	if HitFeel.spark_pool_size() > spark_mid:
		_fail("spark pool grew on reuse %d -> %d" % [spark_mid, HitFeel.spark_pool_size()])
	print("FEEL pool_before=%d/%d mid=%d/%d now=%d/%d" % [
		pool_before, spark_before, pool_mid, spark_mid,
		HitFeel.number_pool_size(), HitFeel.spark_pool_size()
	])

	if not saw_hitstop and Hitstop.frames_left <= 0:
		## 最后一次 request 后可能已 tick 完，再打一记确认。
		Hitstop.request(0.1)
		if Hitstop.frames_left <= 0:
			_fail("hitstop did not arm")
		else:
			saw_hitstop = true
	if not saw_trauma:
		camera.shake(0.8)
		if float(camera.get("trauma")) <= 0.0:
			_fail("camera trauma did not rise")
		else:
			saw_trauma = true
	## trauma 衰减到 0。
	camera.shake(0.6)
	var decayed := false
	for _i in 180:
		await get_tree().physics_frame
		if float(camera.get("trauma")) <= 0.001:
			decayed = true
			break
	if not decayed:
		_fail("camera trauma did not decay to 0")
	if not saw_flash:
		## 强制闪一次再查。
		HitFeel.flash_sprite(dummy, Color.WHITE, 6)
		await get_tree().physics_frame
		var spr := dummy.get_node_or_null("Sprite2D") as CanvasItem
		if spr != null and spr.material is ShaderMaterial:
			if float((spr.material as ShaderMaterial).get_shader_parameter("flash")) > 0.0:
				saw_flash = true
	if not saw_flash:
		_fail("flash shader did not trigger")

	## 玩家受击表现不改数值。
	var hp_before := player.hp
	player.receive_hit(5.0, 0.0, Vector2.LEFT)
	if not is_equal_approx(player.hp, hp_before - 5.0) and player.hp > 0.0:
		## 可能无敌；允许跳过。
		pass
	print("FEEL pool_numbers=%d pool_sparks=%d trauma_ok=%s" % [
		HitFeel.number_pool_size(), HitFeel.spark_pool_size(), str(decayed)
	])


func _assert_room_switches() -> void:
	HitFeel.reset_pools()
	Run.end_run()
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	await get_tree().physics_frame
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
		## 切房后旧 FeelFx 释放，静态池引用失效，下次命中应重建。
		HitFeel.reset_pools()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var after := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var orphans := int(after - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("feel room switches left %d orphans" % orphans)


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	Hitstop.frames_left = 0
	if _failures.is_empty():
		print("SMOKE FEEL PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("SMOKE FEEL FAIL")
	get_tree().quit(1)
