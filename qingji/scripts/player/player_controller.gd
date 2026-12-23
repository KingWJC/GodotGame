class_name PlayerController
extends CharacterBody2D

const AudioCue = preload("res://scripts/audio/audio_manager.gd")

@export var config: MovementConfig
@export var weapon: WeaponDef

@onready var motor: PlayerMotor = $Motor
@onready var state_machine: Node = $StateMachine
@onready var hurtbox: Area2D = $Hurtbox
@onready var aim_pivot: Node2D = $AimPivot
@onready var weapon_hitbox: Area2D = $HitboxWeapon

var might: int = 0
## 0 强制不暴击，1 强制暴击，2 正常掷骰（战斗 RNG）。旧测试显式设 0。
var crit_mode: int = 2
var hp: float = 250.0
var max_hp: float = 250.0
var hits_taken: int = 0
var last_damage_taken: float = 0.0
var attack_combo_index: int = 0
var _death_reported: bool = false

var facing: Vector2 = Vector2.RIGHT
var dash_direction: Vector2 = Vector2.RIGHT
var charges: int = 0
var invulnerable: bool = false
var invuln_frames_left: int = 0
## H6 冰箭减速帧；冰面滑行标记（由 IceSlipZone 写入）。
var frost_slow_frames: int = 0
var on_ice: bool = false

var _recharge_left: Array[int] = []


func apply_frost_slow(frames: int) -> void:
	frost_slow_frames = maxi(frost_slow_frames, maxi(0, frames))


func _ready() -> void:
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING
	if config != null:
		charges = config.dash_charges
		var vigor := Run.vigor if Run.active else 0
		max_hp = config.max_hp_for_vigor(vigor)
		hp = max_hp
	if Run.active and Run.has_permanent_for_run("hp"):
		max_hp += 10.0
		hp += 10.0


func receive_hit(amount: float, _knockback: float, _from_dir: Vector2, source: Node = null) -> void:
	if _death_reported or invulnerable or amount <= 0.0:
		return
	var taken := amount
	if Run.active:
		var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
		taken *= float(BoonHooks.incoming_damage_mult())
	var guarded := Run.active and Run.guard_frames > 0
	if guarded:
		taken *= 0.5
	hp -= taken
	hits_taken += 1
	last_damage_taken = taken
	AudioCue.cue("hit")
	HitFeel.on_player_hurt(self)
	## 护盾反弹 50%：占位解释为「原始伤害的 50%」回敬来源；无来源不反弹。
	if guarded and source != null and is_instance_valid(source) and source != self \
			and source.has_method("receive_hit"):
		var reflect_amount := amount * 0.5
		if reflect_amount > 0.0:
			source.call("receive_hit", reflect_amount, 0.0, -_from_dir if _from_dir.length_squared() > 0.0001 else Vector2.ZERO)
	if hp <= 0.0:
		hp = 0.0
		_death_reported = true
		AudioCue.cue("death")
		if Run.active:
			Run.show_result(false)
		return
	if config != null:
		start_invuln_frames(config.frames_at_60(config.hit_invuln_seconds))
	if Run.active:
		Run.add_resolve(5)
		Run.reflect_thorns()


func read_move_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func set_facing(direction: Vector2) -> void:
	if direction.length_squared() == 0.0:
		return
	facing = direction.normalized()
	aim_pivot.rotation = facing.angle()


func wants_dash() -> bool:
	return can_combat_input() and charges > 0 and Input.is_action_just_pressed("dash")


func wants_light_attack() -> bool:
	return can_combat_input() and weapon != null and Input.is_action_just_pressed("light_attack")


func wants_heavy_attack() -> bool:
	return can_combat_input() and weapon != null and weapon.heavy != null \
		and Input.is_action_just_pressed("heavy_attack")


func can_combat_input() -> bool:
	if get_tree() != null and get_tree().paused:
		return false
	if Run.active and Run.reward_open:
		return false
	return true


func equip_weapon(next: WeaponDef) -> void:
	weapon = next


func is_attacking() -> bool:
	if state_machine == null:
		return false
	var current := state_machine.get("current") as Node
	if current == null:
		return false
	return current.name == "Attack" or current.name == "HeavyAttack" or current.name == "DashStrike"


func is_charging_heavy() -> bool:
	if state_machine == null:
		return false
	var current := state_machine.get("current") as Node
	return current != null and current.name == "ChargeHeavy"


func arm_dash(direction: Vector2) -> void:
	var dir := direction
	if dir.length_squared() == 0.0:
		dir = facing
	if dir.length_squared() == 0.0:
		dir = Vector2.RIGHT
	dash_direction = dir.normalized()
	set_facing(dash_direction)
	charges -= 1
	var recharge_sec := config.dash_recharge_seconds
	if Run.active:
		var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
		recharge_sec = maxf(0.15, recharge_sec + float(BoonHooks.dash_recharge_delta_seconds()))
	var recharge_frames := config.frames_at_60(recharge_sec)
	if Run.active and Run.has_permanent_for_run("dash"):
		recharge_frames = maxi(1, roundi(float(recharge_frames) * 0.85))
	_recharge_left.append(recharge_frames)


func is_dashing() -> bool:
	if state_machine == null:
		return false
	var current := state_machine.get("current") as Node
	return current != null and current.name == "Dash"


func is_recharging() -> bool:
	return not _recharge_left.is_empty()


func tick_dash_recharge() -> void:
	if _recharge_left.is_empty():
		return
	var next: Array[int] = []
	for left: int in _recharge_left:
		var remain := left - 1
		if remain <= 0:
			charges = mini(max_dash_charges(), charges + 1)
		else:
			next.append(remain)
	_recharge_left = next


func begin_invuln() -> void:
	var frames := 8
	if config != null:
		frames = config.frames_at_60(config.dash_invuln_seconds)
	start_invuln_frames(frames)


func start_invuln_frames(frames: int) -> void:
	invuln_frames_left = maxi(invuln_frames_left, frames)
	invulnerable = true
	_set_hurtbox_enabled(false)


func max_dash_charges() -> int:
	var extra := 0
	if config != null and Run.active:
		extra = Run.relic_stacks("relic_plume")
	var base := 2 if config == null else config.dash_charges
	var card_bonus := 0
	if Run.active:
		card_bonus = int(Run.dash_charge_bonus)
	return base + extra + card_bonus


func _unhandled_input(event: InputEvent) -> void:
	if not Run.active or Run.reward_open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("skill_1"):
		Run.try_cast(0)
	elif key_event.is_action_pressed("skill_2"):
		Run.try_cast(1)
	elif key_event.is_action_pressed("ultimate"):
		Run.try_limit_break()


func tick_invuln() -> void:
	if frost_slow_frames > 0:
		frost_slow_frames -= 1
	if not invulnerable:
		return
	invuln_frames_left -= 1
	if invuln_frames_left <= 0:
		invulnerable = false
		invuln_frames_left = 0
		_set_hurtbox_enabled(true)


func _set_hurtbox_enabled(enabled: bool) -> void:
	hurtbox.set_deferred("monitoring", enabled)
	hurtbox.set_deferred("monitorable", enabled)
