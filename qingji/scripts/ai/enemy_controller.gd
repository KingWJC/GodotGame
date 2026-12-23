class_name EnemyController
extends CharacterBody2D

enum StateKind { IDLE, CHASE, ATTACK, HURT, DIE }

const AGGRO_RANGE := 360.0
const HURT_FRAMES := 8
const RETREAT_FRAMES := 18

@export var definition: EnemyDef
@export var ai_enabled: bool = true

var facing: Vector2 = Vector2.LEFT
var hp: float = 1.0
var strike_damage: float = 0.0
var local_hitstop: int = 0
var swing_count: int = 0
var shot_count: int = 0
var shot_distance: float = 0.0
var thrusts_done: int = 0
var feint_done: bool = false
var retreated: bool = false
var hits_taken: int = 0
var last_damage: float = 0.0
var last_blocked: bool = false

var state: StateKind = StateKind.IDLE

var _attack: AttackDef
var _phase: int = 0
var _frames_left: int = 0
var _startup_elapsed: int = 0
var _feint_left: int = 0
var _feint_inserted: bool = false
var _shot_this_swing: bool = false
var _thrusts_this_combo: int = 0
var _retreating: bool = false
var _retreat_left: int = 0
var _hurt_left: int = 0
var _die_left: int = 0
var _boom_wait: int = 0
var _reported_death: bool = false
var _observe_left: int = 0
var _observe_on: bool = false
var _observe_latched: bool = false
var _flash_left: int = 0
var _base_color := Color.WHITE
var _swing: AnimatedSprite2D
var _knockback_vel: Vector2 = Vector2.ZERO
var burn_total_dealt: float = 0.0
var _burn_left: int = 0
var _burn_per_tick: float = 0.0
var _burn_elapsed: int = 0

@onready var _hitbox: Area2D = $Hitbox
@onready var _blast: Area2D = $Blast
@onready var _label: Label = $ObserveLabel
const AudioCue = preload("res://scripts/audio/audio_manager.gd")
const SLASH_FX := preload("res://assets/art/fx/slash_frames.tres")
const CLAW_FX := preload("res://assets/art/fx/claw_frames.tres")
const BOOM_FX := preload("res://assets/art/fx/explosion_frames.tres")

@onready var _sprite: AnimatedSprite2D = $Sprite2D

var _warn: Node2D
var _sprite_base_pos := Vector2.ZERO
var _leaning: bool = false
var _leap_dir: Vector2 = Vector2.ZERO
var _captain_summoned: bool = false
var frost_slow_frames: int = 0


func _ready() -> void:
	add_to_group("enemies")
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	if definition == null:
		push_error("Enemy is missing EnemyDef")
		return
	hp = definition.max_hp
	_apply_sprite()
	_ensure_foot_shadow()
	_warn = (load("res://scripts/combat/attack_warn.gd") as GDScript).new() as Node2D
	_warn.name = "AttackWarn"
	add_child(_warn)
	if definition.explode_radius > 0.0:
		var blast_shape := CircleShape2D.new()
		blast_shape.radius = definition.explode_radius
		_blast.get_node("CollisionShape2D").shape = blast_shape
	## 复用旧帧时用特征色区分新单位（仍可读，非色块占位）。
	if definition.sprite_frames == null or definition.behavior in ["hound", "thrower", "captain", "melee_slow", "frost_archer", "splitter", "ice_lancer", "melee"]:
		_base_color = _color_for(definition.behavior)
	_sprite.modulate = _base_color
	_sprite_base_pos = _sprite.position
	_swing = (load("res://scripts/combat/swing_fx.gd") as GDScript).new() as AnimatedSprite2D
	_swing.name = "SwingFx"
	add_child(_swing)
	_label.visible = false
	_blast.monitoring = false
	_blast.monitorable = false
	_blast.collision_layer = 64
	_blast.collision_mask = 8


func _ensure_foot_shadow() -> void:
	if get_node_or_null("FootShadow") != null:
		return
	var shadow := Polygon2D.new()
	shadow.name = "FootShadow"
	shadow.z_index = -1
	shadow.polygon = PackedVector2Array([
		Vector2(-9, -3), Vector2(9, -3), Vector2(7, 3), Vector2(-7, 3),
	])
	shadow.scale = Vector2(1.0, 0.35)
	shadow.modulate = Color(0, 0, 0, 0.3)
	shadow.position = Vector2(0, 10)
	add_child.call_deferred(shadow)


func _physics_process(delta: float) -> void:
	_sync_visual()
	_tick_observe()
	_tick_flash()
	_tick_burn()
	_tick_attack_warn()
	if state == StateKind.DIE:
		_tick_die()
		return
	## 全局顿帧：冻结 AI / 位移，避免玩家 Hitstop 时敌人仍出招。
	if Hitstop.frozen():
		velocity = Vector2.ZERO
		return
	if _tick_knockback(delta):
		if state == StateKind.HURT:
			_tick_hurt_timer_only()
		return
	if not ai_enabled or definition == null:
		velocity = Vector2.ZERO
		return
	match state:
		StateKind.IDLE:
			_tick_idle()
		StateKind.CHASE:
			_tick_chase(delta)
		StateKind.ATTACK:
			_tick_attack()
		StateKind.HURT:
			_tick_hurt()


func receive_hit(amount: float, knockback_force: float, from_dir: Vector2, is_crit: bool = false) -> void:
	if state == StateKind.DIE or definition == null:
		return
	var final_amount := amount
	last_blocked = false
	if definition.block_ratio > 0.0 and _is_front(from_dir):
		final_amount = amount * (1.0 - definition.block_ratio)
		last_blocked = true
	hp -= final_amount
	hits_taken += 1
	last_damage = final_amount
	if self is BossController:
		AudioCue.cue("boss_hit")
	else:
		AudioCue.cue("enemy_hit")
	HitFeel.on_enemy_hit(self, final_amount, last_blocked, is_crit)
	_apply_knockback(knockback_force, from_dir)
	if hp <= 0.0:
		_enter_die()
	elif ai_enabled:
		state = StateKind.HURT
		_hurt_left = HURT_FRAMES
		_hitbox.set_window_active(false)


func apply_burn(per_tick: float, duration_frames: int = 180) -> void:
	if state == StateKind.DIE:
		return
	_burn_per_tick = per_tick
	_burn_left = duration_frames
	_burn_elapsed = 0


func _tick_burn() -> void:
	if _burn_left <= 0 or state == StateKind.DIE:
		return
	_burn_left -= 1
	_burn_elapsed += 1
	if _burn_elapsed % 60 != 0:
		return
	var dmg := _burn_per_tick
	if dmg <= 0.0:
		return
	hp -= dmg
	burn_total_dealt += dmg
	last_damage = dmg
	HitFeel.spawn_number_styled(self, dmg, &"burn")
	HitFeel.flash_sprite(self, Color(1.0, 0.55, 0.2, 1.0), 4)
	if hp <= 0.0:
		_enter_die()


func _apply_knockback(force: float, from_dir: Vector2) -> void:
	if force <= 0.0 or from_dir.length_squared() < 0.0001 or definition == null:
		return
	var scale := clampf(1.0 - definition.knockback_resist, 0.0, 1.0)
	if last_blocked:
		scale *= definition.block_knockback_scale
	if scale <= 0.0:
		return
	_knockback_vel = from_dir.normalized() * force * scale


func _tick_knockback(delta: float) -> bool:
	if _knockback_vel.length_squared() < 1.0:
		_knockback_vel = Vector2.ZERO
		return false
	velocity = _knockback_vel
	move_and_slide()
	_clamp_to_playable()
	var decay := 1400.0
	var feel := HitFeel.config()
	if feel != null:
		decay = feel.knockback_decay
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, decay * delta)
	return true


func is_observe_visible() -> bool:
	return _label.visible


func observe_text() -> String:
	return _label.text


func _tick_idle() -> void:
	var player := _player()
	if player == null:
		return
	if global_position.distance_to(player.global_position) <= AGGRO_RANGE:
		state = StateKind.CHASE


func apply_frost_slow(frames: int) -> void:
	frost_slow_frames = maxi(frost_slow_frames, maxi(0, frames))


func _tick_chase(_delta: float) -> void:
	if frost_slow_frames > 0:
		frost_slow_frames -= 1
	var player := _player()
	if player == null:
		state = StateKind.IDLE
		return
	var offset := player.global_position - global_position
	var dist := offset.length()
	var dir := Vector2.RIGHT if dist < 0.001 else offset / dist
	facing = dir
	if definition.behavior in ["archer", "thrower", "frost_archer"]:
		var band := 8.0
		var keep := definition.keep_range if definition.keep_range > 0.0 else 180.0
		if dist > keep + band:
			_move(dir)
		elif dist < keep - band:
			_move(-dir)
		else:
			velocity = Vector2.ZERO
			_begin_attack()
		return
	if definition.behavior == "captain" and not _captain_summoned and hp <= definition.max_hp * 0.65:
		_captain_try_summon()
	if dist <= definition.attack_range:
		velocity = Vector2.ZERO
		_begin_attack()
		return
	_move(dir)


func _begin_attack() -> void:
	state = StateKind.ATTACK
	_thrusts_this_combo = 0
	_retreating = false
	_begin_swing()


func _begin_swing() -> void:
	_attack = definition.attack
	strike_damage = definition.damage * _attack.motion
	_phase = 0
	_frames_left = _attack.startup
	_startup_elapsed = 0
	_feint_left = 0
	_feint_inserted = false
	_shot_this_swing = false
	_leap_dir = Vector2.ZERO
	local_hitstop = 0
	_hitbox.begin_swing(_attack)
	if definition.behavior not in ["archer", "thrower", "frost_archer"]:
		AudioCue.cue("slash")
		_play_swing_fx()


func _tick_attack() -> void:
	if _retreating:
		_move(-facing)
		_retreat_left -= 1
		if _retreat_left <= 0:
			retreated = true
			state = StateKind.CHASE
		return
	if local_hitstop > 0:
		local_hitstop -= 1
		return
	if _feint_left > 0:
		_feint_left -= 1
		velocity = Vector2.ZERO
		return
	var half := maxi(1, int(_attack.startup / 2.0))
	if _phase == 0 and definition.feint_pause_frames > 0 and not _feint_inserted and _startup_elapsed == half:
		_feint_inserted = true
		feint_done = true
		_feint_left = definition.feint_pause_frames
		velocity = Vector2.ZERO
		return
	_aim_at_player()
	## 扑咬/冲锋：判定窗内沿朝向位移。
	if _phase == 1 and (_leap_dir.length_squared() > 0.01):
		var leap_spd := definition.speed * (2.4 if definition.behavior == "hound" else 2.0)
		velocity = _leap_dir * leap_spd
		move_and_slide()
	_frames_left -= 1
	if _phase == 0:
		_startup_elapsed += 1
	elif _phase == 1 and definition.behavior not in ["archer", "thrower", "frost_archer"]:
		_hitbox.place()
		_hitbox.poll_hits()
	if _frames_left > 0:
		return
	if _phase == 0:
		_phase = 1
		_frames_left = _attack.active
		if definition.behavior == "archer" or definition.behavior == "frost_archer":
			_spawn_arrow(definition.behavior == "frost_archer")
		elif definition.behavior == "thrower":
			_spawn_spear()
		else:
			if definition.behavior in ["hound", "captain", "melee_slow"]:
				_leap_dir = facing
			_hitbox.set_window_active(true)
			swing_count += 1
	elif _phase == 1:
		_hitbox.set_window_active(false)
		_leap_dir = Vector2.ZERO
		if definition.behavior == "ice_lancer":
			_spawn_ice_trail()
		_phase = 2
		_frames_left = _attack.recovery
	else:
		_finish_swing()


func _finish_swing() -> void:
	_hitbox.set_window_active(false)
	_thrusts_this_combo += 1
	if definition.behavior == "lancer" or definition.behavior == "ice_lancer":
		thrusts_done = _thrusts_this_combo
	if _thrusts_this_combo < definition.combo_count:
		_begin_swing()
		return
	if definition.behavior == "lancer" or definition.behavior == "ice_lancer":
		_retreating = true
		_retreat_left = RETREAT_FRAMES
		return
	state = StateKind.CHASE


func _tick_hurt() -> void:
	velocity = Vector2.ZERO
	_tick_hurt_timer_only()


func _tick_hurt_timer_only() -> void:
	_hurt_left -= 1
	if _hurt_left <= 0:
		state = StateKind.CHASE


func _enter_die() -> void:
	if state == StateKind.DIE:
		return
	state = StateKind.DIE
	velocity = Vector2.ZERO
	if definition.behavior == "servant" and _sprite != null:
		_base_color = Color(0.45, 0.45, 0.45)
		_sprite.modulate = _base_color
	_hitbox.set_window_active(false)
	_die_left = definition.explode_delay_frames
	_boom_wait = 0
	if definition.behavior == "splitter":
		_spawn_shards()
	if not _reported_death:
		_reported_death = true
		AudioCue.cue("death")
		Events.enemy_died.emit(definition.id)
	if definition.explode_delay_frames <= 0:
		_spawn_corpse()
		queue_free()


func _tick_die() -> void:
	if definition.explode_delay_frames <= 0:
		queue_free()
		return
	## 仆从死亡爆炸地面预警（半径取 explode_radius）。
	if _warn != null and definition.explode_radius > 0.0:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.04)
		_warn.call("show_ground_ring", definition.explode_radius, Color(1.0, 0.35, 0.2, 1.0), pulse)
	if _boom_wait > 0:
		_boom_wait -= 1
		if _boom_wait == 0:
			_poll_blast()
			queue_free()
		return
	_die_left -= 1
	if _die_left <= 0:
		_blast.set_deferred("monitoring", true)
		_boom_wait = 2


func _poll_blast() -> void:
	_spawn_burst(BOOM_FX, global_position, 1.2)
	for area: Area2D in _blast.get_overlapping_areas():
		var target := area.get_parent()
		if target != null and target.has_method("receive_hit"):
			target.receive_hit(definition.damage, 0.0, Vector2.ZERO)


func _spawn_arrow(frost: bool = false) -> void:
	if _shot_this_swing:
		return
	_shot_this_swing = true
	var arrow := (load("res://scenes/enemies/arrow.tscn") as PackedScene).instantiate() as EnemyArrow
	arrow.setup(facing, strike_damage)
	if frost and arrow.has_method("set_frost"):
		arrow.call("set_frost", true)
	elif frost:
		arrow.set_meta("frost_slow", true)
	arrow.global_position = global_position + facing * 18.0
	get_parent().add_child(arrow)
	shot_count += 1
	shot_distance = _distance_to_player()


func _spawn_shards() -> void:
	## 裂冰傀：死亡裂 2 小冰渣（计入击杀，不另开波次）。
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var shard_def := load("res://data/enemies/ice_shard.tres") as EnemyDef
	var parent := get_parent()
	if packed == null or shard_def == null or parent == null:
		return
	var spawned: Array = []
	for i in 2:
		var shard := packed.instantiate() as EnemyController
		shard.definition = shard_def.duplicate(true) as EnemyDef
		shard.position = position + Vector2(-18.0 + float(i) * 36.0, 12.0)
		parent.add_child(shard)
		spawned.append(shard)
	if Run.has_method("register_wave_enemies"):
		Run.call("register_wave_enemies", spawned)


func _spawn_ice_trail() -> void:
	var ice: Node = (load("res://scripts/ai/ice_patch.gd") as GDScript).new()
	ice.name = "LancerIce"
	ice.set("damage", definition.damage * 0.5)
	ice.set("frames_left", 120)
	ice.set("radius_px", 28.0)
	var parent := get_parent()
	if parent == null:
		add_child(ice)
	else:
		parent.add_child(ice)
		if ice is Node2D:
			(ice as Node2D).global_position = global_position


func _spawn_spear() -> void:
	if _shot_this_swing:
		return
	_shot_this_swing = true
	var spear := (load("res://scripts/ai/spear_proj.gd") as GDScript).new() as Area2D
	spear.call("setup", facing, strike_damage)
	spear.global_position = global_position + facing * 20.0
	var parent := get_parent()
	if parent == null:
		parent = get_tree().root
	parent.add_child(spear)
	shot_count += 1
	shot_distance = _distance_to_player()
	AudioCue.cue("slash")


func _captain_try_summon() -> void:
	if _captain_summoned:
		return
	_captain_summoned = true
	var packed := load("res://scenes/enemies/enemy.tscn") as PackedScene
	var servant_def := load("res://data/enemies/servant.tres") as EnemyDef
	if packed == null or servant_def == null:
		return
	var minion := packed.instantiate() as EnemyController
	minion.definition = servant_def.duplicate(true) as EnemyDef
	minion.position = position + Vector2(-28, 18)
	var parent := get_parent()
	if parent == null:
		return
	parent.add_child(minion)
	## 召唤体计入清房监听。
	if Run.has_method("register_wave_enemies"):
		Run.call("register_wave_enemies", [minion])


func _tick_observe() -> void:
	var player := _player()
	if player == null or definition == null:
		_hide_observe(false)
		return
	var near := global_position.distance_to(player.global_position) <= 120.0
	if not near:
		_observe_latched = false
		_hide_observe(false)
		return
	if not _observe_on and not _observe_latched:
		_observe_on = true
		_observe_left = 120
		_label.visible = true
	if not _observe_on:
		return
	_label.text = "%s\n%d/%d\n%s" % [
		definition.display_name,
		maxi(0, int(round(hp))),
		int(round(definition.max_hp)),
		definition.observe_tag,
	]
	_observe_left -= 1
	if _observe_left <= 0:
		_hide_observe(true)


func _hide_observe(latch: bool) -> void:
	_observe_on = false
	_label.visible = false
	if latch:
		_observe_latched = true


func _tick_flash() -> void:
	if _flash_left <= 0:
		return
	_flash_left -= 1
	if _flash_left == 0 and _sprite != null:
		_sprite.modulate = _base_color


func _is_front(from_dir: Vector2) -> bool:
	if from_dir.length_squared() < 0.0001 or facing.length_squared() < 0.0001:
		return false
	var angle := absf(facing.angle_to(-from_dir.normalized()))
	return angle <= deg_to_rad(definition.block_arc_degrees * 0.5)


func _aim_at_player() -> void:
	var player := _player()
	if player == null:
		return
	var offset := player.global_position - global_position
	if offset.length_squared() < 0.0001:
		return
	facing = offset.normalized()


func _move(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		velocity = Vector2.ZERO
		return
	var spd := definition.speed
	if frost_slow_frames > 0:
		spd *= 0.65
	velocity = dir.normalized() * spd
	move_and_slide()
	_clamp_to_playable()


func _clamp_to_playable() -> void:
	## 门格无碰撞，AI 会溜出入口；用 playable_rect 内缩 1 格关住。
	var room := get_parent()
	if room == null or not room.has_meta("playable_rect"):
		return
	var r: Rect2 = room.get_meta("playable_rect")
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	global_position = global_position.clamp(r.position, r.position + r.size)


func _distance_to_player() -> float:
	var player := _player()
	if player == null:
		return 9999.0
	return global_position.distance_to(player.global_position)


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _apply_sprite() -> void:
	if _sprite == null or definition == null or definition.sprite_frames == null:
		return
	_sprite.sprite_frames = definition.sprite_frames
	var sprite_scale := definition.sprite_scale
	_sprite.scale = Vector2(sprite_scale, sprite_scale)
	_sprite.offset = Vector2(0, -4.0 if sprite_scale < 2.25 else -2.0)
	_base_color = Color.WHITE


func _sync_visual() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var action := "idle"
	if state == StateKind.DIE:
		action = "dead"
	elif state == StateKind.ATTACK and not _retreating:
		action = "attack"
	elif velocity.length() > 1.0:
		action = "walk"
	var anim := "dead" if action == "dead" else "%s_%s" % [action, _facing_anim()]
	if not _sprite.sprite_frames.has_animation(anim):
		return
	if _sprite.animation != anim or not _sprite.is_playing():
		_sprite.play(anim)


## 前摇闪色/前倾、弓手瞄准线、盾卫正面亮盾。不改帧数。
func _tick_attack_warn() -> void:
	if _warn == null:
		return
	var startup := state == StateKind.ATTACK and _phase == 0 and not _retreating and _feint_left <= 0
	if startup:
		_leaning = true
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.035)
		if _flash_left <= 0 and _sprite != null:
			_sprite.modulate = _base_color.lerp(Color(1.35, 0.55, 0.35, 1.0), 0.35 + 0.25 * pulse)
		_sprite.position = _sprite_base_pos + facing * (2.0 + pulse * 2.0)
		_warn.call("show_charge_glow", facing * 14.0, Color(1.0, 0.65, 0.3, 1.0))
		if definition != null and definition.behavior in ["archer", "thrower", "frost_archer"]:
			_warn.call("show_aim_line", Vector2.ZERO, facing, 140.0 if definition.behavior != "archer" else 120.0)
		elif definition != null and _attack != null:
			var r := maxf(_attack.hitbox_size.x, _attack.hitbox_size.y) * 0.55
			if definition.behavior == "hound":
				r = maxf(r, 22.0)
				_warn.call("show_ground_ring", r, Color(0.45, 0.9, 0.35, 1.0), pulse)
			elif r > 8.0:
				_warn.call("show_ground_ring", r, Color(1.0, 0.45, 0.25, 1.0), pulse * 0.5)
	else:
		if _leaning and _sprite != null:
			_sprite.position = _sprite_base_pos
			if _flash_left <= 0:
				_sprite.modulate = _base_color
			_leaning = false
		if state != StateKind.DIE:
			_warn.call("clear_all")
	## 盾卫：正面朝向玩家时盾牌常亮（格挡面提示）。
	if definition != null and definition.block_ratio > 0.0 and state != StateKind.DIE:
		var player := _player()
		var show_shield := false
		if player != null:
			var from_player := global_position - player.global_position
			show_shield = _is_front(from_player)
		_warn.call("show_shield", facing, show_shield)


func _play_swing_fx() -> void:
	if _swing == null or definition == null:
		return
	var frames: SpriteFrames = (CLAW_FX if definition.behavior == "servant" else SLASH_FX) as SpriteFrames
	var reach := 22.0
	var fx_scale := 1.0
	if definition.behavior == "servant":
		reach = 18.0
	elif definition.sprite_scale > 2.25:
		reach = 28.0
		fx_scale = 1.35
	_swing.arm(frames, facing, reach, fx_scale)


func _spawn_corpse() -> void:
	if definition != null and definition.behavior == "servant":
		return
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation("dead"):
		return
	var parent := get_parent()
	if parent == null:
		return
	var corpse := AnimatedSprite2D.new()
	corpse.sprite_frames = _sprite.sprite_frames
	corpse.scale = _sprite.scale
	corpse.offset = _sprite.offset
	corpse.flip_h = facing.x < 0.0
	corpse.speed_scale = 3.0
	corpse.z_index = 1
	parent.add_child(corpse)
	corpse.global_position = global_position
	corpse.play("dead")
	corpse.animation_finished.connect(corpse.queue_free)


func _spawn_burst(frames: SpriteFrames, at: Vector2, sprite_scale: float) -> void:
	if frames == null:
		return
	var parent := get_parent()
	if parent == null:
		return
	var burst := AnimatedSprite2D.new()
	burst.sprite_frames = frames
	burst.scale = Vector2(sprite_scale, sprite_scale)
	burst.z_index = 3
	parent.add_child(burst)
	burst.global_position = at
	burst.play("play")
	burst.animation_finished.connect(burst.queue_free)


func _facing_anim() -> String:
	if absf(facing.x) > absf(facing.y):
		return "left" if facing.x < 0.0 else "right"
	return "down" if facing.y > 0.0 else "up"


func _color_for(behavior: String) -> Color:
	match behavior:
		"archer":
			return Color(0.45, 0.7, 0.4)
		"servant":
			return Color(0.55, 0.35, 0.75)
		"shield":
			return Color(0.5, 0.55, 0.65)
		"lancer":
			return Color(0.35, 0.6, 0.9)
		"hound":
			return Color(0.55, 0.85, 0.4)
		"thrower":
			return Color(0.95, 0.72, 0.35)
		"captain":
			return Color(0.4, 0.7, 0.45)
		"melee_slow":
			return Color(0.55, 0.75, 0.95)
		"frost_archer":
			return Color(0.65, 0.85, 1.0)
		"splitter":
			return Color(0.7, 0.9, 1.0)
		"ice_lancer":
			return Color(0.45, 0.7, 1.0)
		"melee":
			return Color(0.8, 0.92, 1.0)
		_:
			return Color(0.8, 0.35, 0.3)
