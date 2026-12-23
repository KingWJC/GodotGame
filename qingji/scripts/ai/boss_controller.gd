class_name BossController
extends EnemyController

## 招式前摇：三连/召唤用 Boss 下限 0.25s（15 帧）；扇形 18 帧为占位；地刺 0.4s=24 帧；假动作另停 0.15s=9 帧。
## 二阶段攻速 +20%：三连、扇形、召唤、假动作的前摇和收招按帧数 / 1.2 取整。地刺延迟保持 0.4 秒，并留下 3 秒冰面。

const MOVE_IDS: Array[String] = ["triple", "sweep", "spike", "summon", "feint", "pillar"]
const FEINT_PAUSE_FRAMES := 9
const ICE_FRAMES := 180
const PILLAR_WARN_FRAMES := 24 ## 碎柱坠落预警 0.4s

var phase2: bool = false
var phase2_hp: float = -1.0
var finished_moves: Dictionary = {}
var summon_count: int = 0
var thrusts_this_move: int = 0
var spawned_ice_frames: int = 0
var last_startup_frames: int = 0
var scripted: bool = false
var pillar_drops: int = 0
var phase2_ring_spawned: bool = false

var _move_id: String = ""
var _move_attack: AttackDef
var _step: String = ""
var _left: int = 0
var _startup_seen: int = 0
var _pause_left: int = 0
var _feint_used: bool = false
var _thrust_i: int = 0
var _pattern: int = 0
var _victory_sent: bool = false
var _pillar_spots: Array[Vector2] = []


func _ready() -> void:
	super._ready()
	add_to_group("boss")
	if definition == null or definition.sprite_frames == null:
		_base_color = Color(0.62, 0.86, 1.0)
		if _sprite != null:
			_sprite.modulate = _base_color


func debug_execute(move_id: String) -> void:
	scripted = true
	ai_enabled = true
	finished_moves.erase(move_id)
	state = StateKind.ATTACK
	_start_move(move_id)


func startup_text(move_id: String) -> String:
	var attack := _load_attack(move_id)
	if move_id == "feint":
		return "%d+%d" % [attack.startup, FEINT_PAUSE_FRAMES]
	return str(attack.startup)


func receive_hit(amount: float, knockback: float, from_dir: Vector2, is_crit: bool = false) -> void:
	super.receive_hit(amount, knockback, from_dir, is_crit)
	if definition == null:
		return
	if hp <= 0.0:
		_notify_victory()
		return
	if not phase2 and hp <= definition.max_hp * 0.5:
		phase2 = true
		phase2_hp = hp
		_spawn_phase2_ring()


func _notify_victory() -> void:
	if _victory_sent or not Run.active:
		return
	_victory_sent = true
	var room := get_parent()
	if room != null and room.has_method("open_exit"):
		room.open_exit()
	## 区 Boss：区 1→进区 2；区 2→最终结算。由 Run 统一调度。
	if Run.has_method("on_region_boss_cleared"):
		Run.call("on_region_boss_cleared")
	else:
		Run.schedule_result(true, 48)


## 击杀后多留一会儿再清节点，方便死亡动画与结算错开。
func _enter_die() -> void:
	if state == StateKind.DIE:
		return
	state = StateKind.DIE
	velocity = Vector2.ZERO
	_hitbox.set_window_active(false)
	_die_left = 36
	_boom_wait = 0
	if not _reported_death:
		_reported_death = true
		AudioCue.cue("death")
		Events.enemy_died.emit(definition.id if definition else "boss")
	if _sprite != null:
		_sprite.modulate = Color(0.55, 0.7, 1.0, 0.85)


func _tick_die() -> void:
	_die_left -= 1
	if _sprite != null:
		_sprite.modulate.a = clampf(float(_die_left) / 36.0, 0.15, 1.0)
	if _die_left <= 0:
		_spawn_corpse()
		queue_free()


func _tick_chase(_delta: float) -> void:
	if scripted:
		state = StateKind.IDLE
		return
	super._tick_chase(_delta)


func _begin_attack() -> void:
	var move_id: String = MOVE_IDS[_pattern % MOVE_IDS.size()]
	_pattern += 1
	state = StateKind.ATTACK
	_start_move(move_id)


func _tick_attack() -> void:
	if _pause_left > 0:
		_pause_left -= 1
		return
	if _step == "startup" and _move_id == "feint" and not _feint_used and _startup_seen == maxi(1, int(_move_attack.startup / 2.0)):
		_feint_used = true
		feint_done = true
		_pause_left = FEINT_PAUSE_FRAMES
		return
	_left -= 1
	if _step == "startup":
		_startup_seen += 1
	elif _step == "active" and _move_id != "summon":
		_aim()
		_hitbox.place()
		_hitbox.poll_hits()
	if _left > 0:
		return
	_advance_move()


func _start_move(move_id: String) -> void:
	_move_id = move_id
	_move_attack = _load_attack(move_id)
	_thrust_i = 0
	thrusts_this_move = 0
	_begin_startup()


func _begin_startup() -> void:
	_step = "startup"
	_startup_seen = 0
	_feint_used = false
	_pause_left = 0
	_left = _startup_frames()
	last_startup_frames = _left
	AudioCue.cue("slash")
	_play_swing_fx()
	_hitbox.set_window_active(false)
	_aim()
	if _move_id == "pillar":
		_pillar_spots = _compute_pillar_spots()


## Boss 前摇预警；地刺/碎柱用地面圈（0.4s）。
func _tick_attack_warn() -> void:
	if _warn == null:
		return
	var startup := state == StateKind.ATTACK and _step == "startup" and _pause_left <= 0
	if startup:
		_leaning = true
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.035)
		if _flash_left <= 0 and _sprite != null:
			_sprite.modulate = _base_color.lerp(Color(0.7, 0.9, 1.35, 1.0), 0.4 + 0.25 * pulse)
		if _sprite != null:
			_sprite.position = _sprite_base_pos + facing * (3.0 + pulse * 2.0)
		_warn.call("show_charge_glow", facing * 18.0, Color(0.55, 0.8, 1.0, 1.0))
		if _move_id == "spike":
			_warn.call("show_ground_ring", 36.0, Color(0.45, 0.75, 1.0, 1.0), pulse)
		elif _move_id == "pillar":
			## 碎柱坠落：每个预落点都画预警圈。
			_warn.call("show_ground_rings", _pillar_spots, 28.0, Color(0.85, 0.55, 0.3, 1.0), pulse)
			_warn.call("show_charge_glow", Vector2(0, -20), Color(1.0, 0.7, 0.35, 1.0))
		elif _move_attack != null:
			var r := maxf(_move_attack.hitbox_size.x, _move_attack.hitbox_size.y) * 0.5
			_warn.call("show_ground_ring", maxf(r, 16.0), Color(0.7, 0.85, 1.0, 1.0), pulse * 0.6)
	else:
		if _leaning and _sprite != null:
			_sprite.position = _sprite_base_pos
			if _flash_left <= 0:
				_sprite.modulate = _base_color
			_leaning = false
		if state != StateKind.DIE:
			_warn.call("clear_all")


func _advance_move() -> void:
	if _step == "startup":
		_enter_active()
		return
	if _step == "active":
		_hitbox.set_window_active(false)
		_step = "recovery"
		_left = _recovery_frames()
		return
	if _move_id == "triple" and _thrust_i < 2:
		_thrust_i += 1
		_begin_startup()
		return
	_finish_move()


func _enter_active() -> void:
	_step = "active"
	_left = _move_attack.active
	strike_damage = definition.damage * _move_attack.motion
	if _move_id == "summon":
		_summon_archers()
		return
	if _move_id == "pillar":
		_drop_pillars()
		return
	if _move_id == "triple":
		thrusts_this_move = _thrust_i + 1
		thrusts_done = thrusts_this_move
	_hitbox.begin_swing(_move_attack)
	_hitbox.set_window_active(true)
	if _move_id == "spike" and phase2:
		_spawn_ice()


func _finish_move() -> void:
	_hitbox.set_window_active(false)
	finished_moves[_move_id] = true
	state = StateKind.IDLE if scripted else StateKind.CHASE


func _startup_frames() -> int:
	if _move_id == "spike" or _move_id == "pillar":
		return _move_attack.startup
	return _scaled(_move_attack.startup)


func _recovery_frames() -> int:
	return _scaled(_move_attack.recovery)


func _scaled(frames: int) -> int:
	if not phase2:
		return frames
	return maxi(1, roundi(float(frames) / 1.2))


func _summon_archers() -> void:
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var archer_def := load("res://data/enemies/archer.tres") as EnemyDef
	for index in 2:
		var archer := packed.instantiate() as EnemyController
		archer.definition = archer_def
		archer.position = Vector2(-40.0 + float(index) * 80.0, 36.0)
		add_child(archer)
		summon_count += 1


func _spawn_ice() -> void:
	var ice: Node = (load("res://scripts/ai/ice_patch.gd") as GDScript).new()
	ice.name = "IceField"
	ice.set("damage", definition.damage)
	ice.set("frames_left", ICE_FRAMES)
	spawned_ice_frames = ICE_FRAMES
	add_child(ice)


func _compute_pillar_spots() -> Array[Vector2]:
	## 相对 Boss：玩家附近 + 侧翼各一（场地机制）。
	var spots: Array[Vector2] = []
	var player := _player()
	if player != null:
		spots.append(to_local(player.global_position))
	spots.append(Vector2(-80, 20))
	spots.append(Vector2(80, -10))
	return spots


func _drop_pillars() -> void:
	pillar_drops += 1
	var dmg := definition.damage * (_move_attack.motion if _move_attack else 1.2)
	for spot in _pillar_spots:
		var impact := _PillarImpact.new()
		impact.name = "PillarImpact"
		impact.damage = dmg
		impact.position = spot
		add_child(impact)
	var parent := get_parent()
	if parent == null:
		parent = self
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.burst_path(parent, "res://assets/art/fx/explosion_frames.tres", global_position, facing, 1.8, false, Color(0.75, 0.85, 1.0))
	Fx.shake(0.35)


class _PillarImpact extends Area2D:
	var damage: float = 25.0
	var _life: int = 16
	var _hit: bool = false

	func _ready() -> void:
		collision_layer = 512
		collision_mask = 8
		monitoring = true
		monitorable = false
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 28.0
		shape.shape = circle
		add_child(shape)
		var spr := Sprite2D.new()
		spr.texture = load("res://assets/art/tiles/pillar_block.png") as Texture2D
		spr.centered = true
		spr.scale = Vector2(1.1, 1.4)
		spr.modulate = Color(0.7, 0.8, 1.0, 0.95)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(spr)
		area_entered.connect(_on_area)

	func _physics_process(_delta: float) -> void:
		_life -= 1
		if _life <= 0:
			queue_free()

	func _on_area(area: Area2D) -> void:
		if _hit:
			return
		var t := area.get_parent()
		if t == null or not t.has_method("receive_hit"):
			return
		if not (t.is_in_group("player") or t.is_in_group("run_player")):
			return
		_hit = true
		t.call("receive_hit", damage, 40.0, Vector2.DOWN)


func _spawn_phase2_ring() -> void:
	if phase2_ring_spawned:
		return
	phase2_ring_spawned = true
	var mark := get_parent().get_node_or_null("Phase2RingMark") if get_parent() else null
	var at := global_position
	if mark is Node2D:
		at = (mark as Node2D).global_position
	var ice: Node = (load("res://scripts/ai/ice_patch.gd") as GDScript).new()
	ice.name = "Phase2IceRing"
	ice.set("damage", definition.damage * 0.8)
	ice.set("frames_left", 9999)
	ice.set("radius_px", 72.0)
	var parent := get_parent()
	if parent == null:
		add_child(ice)
	else:
		parent.add_child(ice)
		if ice is Node2D:
			(ice as Node2D).global_position = at
	## 视觉环
	var ring := Polygon2D.new()
	ring.name = "IceRingVis"
	ring.color = Color(0.45, 0.75, 1.0, 0.22)
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 72.0)
	ring.polygon = pts
	if ice is Node:
		ice.add_child(ring)


func _aim() -> void:
	var player := _player()
	if player == null:
		return
	var offset := player.global_position - global_position
	if offset.length_squared() < 0.0001:
		return
	facing = offset.normalized()


func _load_attack(move_id: String) -> AttackDef:
	return load("res://data/attacks/boss_%s.tres" % move_id) as AttackDef
