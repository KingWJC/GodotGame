extends SceneTree

const CELL := 16
const DIRS: Array[String] = ["down", "up", "left", "right"]


func _init() -> void:
	var ok := true
	ok = _save_actor("res://assets/art/player/ninja_green", "res://assets/art/player/player_frames.tres") and ok
	ok = _save_actor("res://assets/art/enemies/bandit", "res://assets/art/enemies/bandit_frames.tres") and ok
	ok = _save_actor("res://assets/art/enemies/archer", "res://assets/art/enemies/archer_frames.tres") and ok
	ok = _save_actor("res://assets/art/enemies/shield", "res://assets/art/enemies/shield_frames.tres") and ok
	ok = _save_actor("res://assets/art/enemies/lancer", "res://assets/art/enemies/lancer_frames.tres") and ok
	ok = _save_actor("res://assets/art/enemies/boss", "res://assets/art/enemies/boss_frames.tres") and ok
	ok = _save_servant() and ok
	ok = _save_fx("res://assets/art/fx/slash_curved.png", 32, 4, "res://assets/art/fx/slash_frames.tres") and ok
	ok = _save_fx("res://assets/art/fx/claw.png", 32, 4, "res://assets/art/fx/claw_frames.tres") and ok
	ok = _save_fx("res://assets/art/fx/explosion.png", 40, 9, "res://assets/art/fx/explosion_frames.tres") and ok
	ok = _save_fx("res://assets/art/fx/skill_ring.png", 32, 4, "res://assets/art/fx/skill_ring_frames.tres", 32, 14.0) and ok
	ok = _save_fx("res://assets/art/fx/skill_spark.png", 32, 6, "res://assets/art/fx/skill_spark_frames.tres", 32, 16.0) and ok
	ok = _save_fx("res://assets/art/fx/skill_whirl.png", 54, 7, "res://assets/art/fx/skill_whirl_frames.tres", 55, 18.0) and ok
	ok = _save_fx("res://assets/art/fx/skill_thrust.png", 66, 6, "res://assets/art/fx/skill_thrust_frames.tres", 50, 18.0) and ok
	ok = _save_fx("res://assets/art/fx/skill_shot.png", 24, 4, "res://assets/art/fx/skill_shot_frames.tres", 24, 12.0) and ok
	ok = _save_fx("res://assets/art/fx/skill_guard.png", 24, 6, "res://assets/art/fx/skill_guard_frames.tres", 26, 12.0) and ok
	ok = _assign_enemies() and ok
	quit(0 if ok else 1)


func _save_actor(prefix: String, out_path: String) -> bool:
	var idle := _tex(prefix + "_idle.png")
	var walk := _tex(prefix + "_walk.png")
	var attack := _tex(prefix + "_attack.png")
	var dead := _tex(prefix + "_dead.png")
	var dash := _tex(prefix + "_dash.png")
	if idle == null or walk == null or attack == null or dead == null or dash == null:
		push_error("missing texture %s" % prefix)
		return false
	var frames := SpriteFrames.new()
	_drop_default(frames)
	for index in DIRS.size():
		var dir := DIRS[index]
		_add_strip(frames, "idle_%s" % dir, idle, index, [0], true, 1.0)
		_add_strip(frames, "walk_%s" % dir, walk, index, [0, 1, 2, 3], true, 10.0)
		_add_strip(frames, "attack_%s" % dir, attack, index, [0], false, 1.0)
	_add_strip(frames, "dead", dead, 0, [0], false, 1.0)
	var jump := _tex_if_exists(prefix + "_jump.png")
	if jump != null:
		for index in DIRS.size():
			_add_strip(frames, "dash_%s" % DIRS[index], jump, index, [0], false, 1.0)
		_add_strip(frames, "dash", jump, 0, [0], false, 1.0)
	else:
		_add_strip(frames, "dash", dash, 0, [0], false, 1.0)
	return _save(frames, out_path)


func _save_servant() -> bool:
	var sheet := _tex("res://assets/art/enemies/servant_sheet.png")
	if sheet == null:
		push_error("missing servant sheet")
		return false
	var frames := SpriteFrames.new()
	_drop_default(frames)
	for index in DIRS.size():
		var dir := DIRS[index]
		_add_strip(frames, "idle_%s" % dir, sheet, index, [0], true, 1.0)
		_add_strip(frames, "walk_%s" % dir, sheet, index, [0, 1, 2, 3], true, 8.0)
		_add_strip(frames, "attack_%s" % dir, sheet, index, [0], false, 1.0)
	_add_strip(frames, "dead", sheet, 0, [0], false, 1.0)
	_add_strip(frames, "dash", sheet, 0, [0], false, 1.0)
	return _save(frames, "res://assets/art/enemies/servant_frames.tres")


func _save_fx(path: String, cell_w: int, count: int, out_path: String, cell_h: int = -1, speed: float = 16.0) -> bool:
	var texture := _tex(path)
	if texture == null:
		push_error("missing fx %s" % path)
		return false
	var height := cell_w if cell_h < 0 else cell_h
	var frames := SpriteFrames.new()
	_drop_default(frames)
	frames.add_animation("play")
	frames.set_animation_loop("play", false)
	frames.set_animation_speed("play", speed)
	for index in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(index * cell_w, 0, cell_w, height)
		frames.add_frame("play", atlas)
	return _save(frames, out_path)


func _assign_enemies() -> bool:
	var table := {
		"res://data/enemies/bandit.tres": ["res://assets/art/enemies/bandit_frames.tres", 2.0],
		"res://data/enemies/archer.tres": ["res://assets/art/enemies/archer_frames.tres", 2.0],
		"res://data/enemies/shield.tres": ["res://assets/art/enemies/shield_frames.tres", 2.0],
		"res://data/enemies/lancer.tres": ["res://assets/art/enemies/lancer_frames.tres", 2.0],
		"res://data/enemies/servant.tres": ["res://assets/art/enemies/servant_frames.tres", 2.0],
		"res://data/enemies/boss.tres": ["res://assets/art/enemies/boss_frames.tres", 2.5],
	}
	for path: String in table:
		var loaded := load(path) as EnemyDef
		if loaded == null:
			push_error("missing enemy def %s" % path)
			return false
		var copy := loaded.duplicate(false) as EnemyDef
		var spec: Array = table[path]
		var frames := load(str(spec[0])) as SpriteFrames
		if frames == null:
			push_error("missing frames %s" % str(spec[0]))
			return false
		copy.sprite_frames = frames
		copy.sprite_scale = float(spec[1])
		if not _save(copy, path):
			return false
	return true


func _drop_default(frames: SpriteFrames) -> void:
	if frames.has_animation("default"):
		frames.remove_animation("default")


func _add_strip(frames: SpriteFrames, anim: String, texture: Texture2D, column: int, rows: Array, looping: bool, speed: float) -> void:
	frames.add_animation(anim)
	frames.set_animation_loop(anim, looping)
	frames.set_animation_speed(anim, speed)
	for row: int in rows:
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(column * CELL, row * CELL, CELL, CELL)
		frames.add_frame(anim, atlas)


func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D


func _tex_if_exists(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _save(resource: Resource, path: String) -> bool:
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("save failed %s err=%s" % [path, err])
		return false
	if resource is SpriteFrames:
		var names := (resource as SpriteFrames).get_animation_names()
		print("SAVED %s [%s]" % [path, ", ".join(names)])
	else:
		print("SAVED %s" % path)
	return true
