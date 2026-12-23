extends Node

## 战斗房波次。同 seed+层+房间 id 序列一致；不消耗奖励 RNG。

signal wave_started(index: int, total: int)
signal all_waves_cleared

var def: RoomDef
var room: Node2D
var wave_count: int = 0
var wave_index: int = -1
var _plan: Array = []
var _alive: Array[Node] = []
var _gap_left: int = 0
var _spawning: bool = false
var _finished: bool = false


func setup(host_room: Node2D, room_def: RoomDef) -> void:
	room = host_room
	def = room_def
	_plan.clear()
	_alive.clear()
	wave_index = -1
	_finished = false
	if def == null or def.wave_max <= 0:
		_finished = true
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _wave_seed()
	wave_count = rng.randi_range(def.wave_min, def.wave_max)
	var pace := load("res://data/config/pace.tres")
	var pool: PackedStringArray = pace.combat_ids if pace != null else PackedStringArray(["bandit", "archer"])
	if pace != null and Run.active and int(Run.region_index) >= 2 and pace.frost_combat_ids.size() > 0:
		pool = pace.frost_combat_ids
	for _w in wave_count:
		var n := rng.randi_range(def.enemies_per_wave_min, def.enemies_per_wave_max)
		var ids: PackedStringArray = PackedStringArray()
		for _i in n:
			ids.append(str(pool[rng.randi_range(0, pool.size() - 1)]))
		_plan.append(ids)
	_spawn_wave(0)


func wave_seed_debug() -> int:
	return _wave_seed()


func plan_snapshot() -> Array:
	return _plan.duplicate(true)


func has_pending_waves() -> bool:
	return not _finished and (wave_index + 1) < wave_count


func is_between_waves() -> bool:
	return _gap_left > 0 or _spawning


func alive_enemies() -> Array[Node]:
	var live: Array[Node] = []
	for e: Node in _alive:
		if is_instance_valid(e):
			live.append(e)
	_alive = live
	return _alive


## 当前波全灭时由 Run 调用。若还有下一波则开间隙并返回 true。
func on_wave_cleared() -> bool:
	_alive.clear()
	if wave_index + 1 >= wave_count:
		_finished = true
		all_waves_cleared.emit()
		return false
	_gap_left = def.wave_gap_frames if def != null else 90
	_warn_next()
	return true


func _physics_process(_delta: float) -> void:
	if _gap_left <= 0:
		return
	_gap_left -= 1
	if _gap_left <= 0:
		_spawn_wave(wave_index + 1)


func _spawn_wave(index: int) -> void:
	if def == null or room == null or index < 0 or index >= _plan.size():
		_finished = true
		return
	_spawning = true
	wave_index = index
	var ids: PackedStringArray = _plan[index]
	var Builder = load("res://scripts/rooms/room_builder.gd")
	var spots: Array[Vector2] = Builder.spawn_spots(def, ids.size())
	var pace := load("res://data/config/pace.tres")
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	_alive.clear()
	for i in ids.size():
		var enemy_id := str(ids[i])
		var source := load("res://data/enemies/%s.tres" % enemy_id) as EnemyDef
		if source == null or packed == null:
			continue
		var hp_scale := 1.0
		if pace != null:
			hp_scale = float(pace.trash_hp_scale)
			if enemy_id == str(pace.elite_id):
				hp_scale = float(pace.elite_hp_scale)
		var definition := source.duplicate(true) as EnemyDef
		definition.max_hp = source.max_hp * hp_scale
		var enemy := packed.instantiate() as EnemyController
		enemy.definition = definition
		enemy.position = spots[i % spots.size()]
		room.add_child(enemy)
		_alive.append(enemy)
	wave_started.emit(wave_index, wave_count)
	_spawning = false
	## 每波都注册，避免与 _bind_enemies 失步导致提前清房弹奖励。
	if Run.has_method("register_wave_enemies"):
		Run.call("register_wave_enemies", _alive)


func _warn_next() -> void:
	var cam := room.get_node_or_null("Camera2D") if room != null else null
	if cam != null and cam.has_method("shake"):
		cam.call("shake", 0.25)
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	if room != null:
		Fx.burst_path(room, "res://assets/art/fx/skill_ring_frames.tres", room.get_node("PlayerSpawn").global_position if room.get_node_or_null("PlayerSpawn") else Vector2.ZERO, Vector2.DOWN, 2.0, false, Color(1.0, 0.6, 0.35, 0.8))


func _wave_seed() -> int:
	var base := 0
	if Run.active:
		base = int(Run.seed) + Run.floor * 1000
	if def != null:
		base += hash(def.id) + 5003
	return base
