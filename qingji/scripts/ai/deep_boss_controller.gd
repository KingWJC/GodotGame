extends BossController

## 深窖守望者：相对区1 Boss 替换 2 招（冲锋 / 暴风雪落冰），二阶段仍铺滑步区。

const DEEP_MOVES: Array[String] = ["triple", "charge", "spike", "blizzard", "feint", "pillar"]
const CHARGE_STARTUP := 18


func _ready() -> void:
	super._ready()
	_base_color = Color(0.55, 0.78, 1.15)
	if _sprite != null:
		_sprite.modulate = _base_color
	if definition == null:
		definition = load("res://data/enemies/deep_watcher.tres") as EnemyDef
		if definition != null:
			hp = definition.max_hp


func _begin_attack() -> void:
	var move_id: String = DEEP_MOVES[_pattern % DEEP_MOVES.size()]
	_pattern += 1
	state = StateKind.ATTACK
	_start_move(move_id)


func _tick_attack_warn() -> void:
	if _warn == null:
		return
	var startup := state == StateKind.ATTACK and _step == "startup" and _pause_left <= 0
	if startup and _move_id == "charge":
		_leaning = true
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)
		_warn.call("show_aim_line", Vector2.ZERO, facing, 120.0)
		_warn.call("show_charge_glow", facing * 22.0, Color(0.5, 0.85, 1.2, 1.0))
		if _sprite != null and _flash_left <= 0:
			_sprite.modulate = _base_color.lerp(Color(0.75, 0.95, 1.4, 1.0), 0.5 + 0.3 * pulse)
		return
	if startup and _move_id == "blizzard":
		_leaning = true
		var pulse2 := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.03)
		_warn.call("show_ground_ring", 48.0, Color(0.55, 0.8, 1.15, 1.0), pulse2)
		_warn.call("show_charge_glow", Vector2(0, -24), Color(0.65, 0.9, 1.3, 1.0))
		return
	super._tick_attack_warn()


func _enter_active() -> void:
	if _move_id == "charge":
		_step = "active"
		_left = _move_attack.active if _move_attack else 8
		strike_damage = definition.damage * (_move_attack.motion if _move_attack else 1.35)
		_hitbox.begin_swing(_move_attack)
		_hitbox.set_window_active(true)
		_do_charge_lunge()
		return
	if _move_id == "blizzard":
		_step = "active"
		_left = _move_attack.active if _move_attack else 6
		strike_damage = definition.damage * (_move_attack.motion if _move_attack else 0.9)
		_drop_blizzard()
		return
	super._enter_active()


func _tick_attack() -> void:
	if _move_id == "charge" and _step == "active":
		## 冲锋窗内位移；命中结算交给父类 active 逻辑，避免双结算。
		velocity = facing.normalized() * (definition.speed * 3.2)
		move_and_slide()
	super._tick_attack()


func _do_charge_lunge() -> void:
	_aim()
	AudioCue.cue("warn")
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.shake(0.28)


func _drop_blizzard() -> void:
	AudioCue.cue("warn")
	var parent := get_parent()
	if parent == null:
		parent = self
	var spots: Array[Vector2] = []
	var player := _player()
	if player != null:
		spots.append(player.global_position)
	spots.append(global_position + Vector2(-96, 40))
	spots.append(global_position + Vector2(96, -20))
	spots.append(global_position + Vector2(0, 80))
	if phase2:
		spots.append(global_position + Vector2(-50, -60))
		spots.append(global_position + Vector2(50, 60))
	for i in spots.size():
		var ice = (load("res://scripts/rooms/hazard_falling_ice.gd") as GDScript).new()
		ice.name = "BossBlizzard_%d" % i
		ice.damage = definition.damage * 0.85
		ice.radius_px = 26.0
		parent.add_child(ice)
		if ice is Node2D:
			(ice as Node2D).global_position = spots[i]
		## 立刻进入预警（不等常规冷却）
		if ice.has_method("force_warn"):
			ice.call("force_warn")
		else:
			ice.set("_phase", "warn")
			ice.set("_left", 21)
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.burst_path(parent, "res://assets/art/fx/explosion_frames.tres", global_position, facing, 1.6, false, Color(0.55, 0.85, 1.25))
	Fx.shake(0.4)


func _summon_archers() -> void:
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var archer_def := load("res://data/enemies/frost_archer.tres") as EnemyDef
	for index in 2:
		var archer := packed.instantiate() as EnemyController
		archer.definition = archer_def
		archer.position = Vector2(-48.0 + float(index) * 96.0, 40.0)
		add_child(archer)
		summon_count += 1


func _spawn_phase2_ring() -> void:
	super._spawn_phase2_ring()
	## 阶段转场：额外铺两条滑步冰带。
	var parent := get_parent()
	if parent == null:
		return
	var size := Vector2(1536, 960)
	if parent.has_method("get") and parent.get("room_def") is RoomDef:
		size = Vector2((parent.room_def as RoomDef).pixel_size())
	for i in 2:
		var zone = (load("res://scripts/rooms/ice_slip_zone.gd") as GDScript).new()
		zone.name = "Phase2Slip_%d" % i
		zone.position = Vector2(size.x * (0.35 + 0.3 * float(i)), size.y * 0.55)
		parent.add_child(zone)
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.burst_path(parent, "res://assets/art/fx/explosion_frames.tres", global_position, facing, 2.0, false, Color(0.6, 0.85, 1.2))
	Fx.shake(0.45)


func _notify_victory() -> void:
	if _victory_sent or not Run.active:
		return
	_victory_sent = true
	var room := get_parent()
	if room != null and room.has_method("open_exit"):
		room.open_exit()
	## 区域 Boss 通关统一走 Run，避免区 1 误弹最终结算。
	if Run.has_method("on_region_boss_cleared"):
		Run.call("on_region_boss_cleared")
	else:
		Run.schedule_result(true, 48)
