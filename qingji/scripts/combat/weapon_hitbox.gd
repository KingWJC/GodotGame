extends Area2D

const AudioCue = preload("res://scripts/audio/audio_manager.gd")

var _attack: AttackDef
var _shape: RectangleShape2D
var _hit_ids: Dictionary = {}
var _damage_scale: float = 1.0


func _ready() -> void:
	collision_layer = 32
	collision_mask = 16
	monitoring = false
	monitorable = false
	_shape = RectangleShape2D.new()
	_shape.size = Vector2(8, 8)
	$CollisionShape2D.shape = _shape
	area_entered.connect(_try_hit)


func begin_swing(attack: AttackDef, damage_scale: float = 1.0) -> void:
	_attack = attack
	_damage_scale = damage_scale
	_hit_ids.clear()
	_shape.size = attack.hitbox_size
	set_window_active(false)
	place()


func set_damage_scale(scale: float) -> void:
	_damage_scale = scale


func set_window_active(active: bool) -> void:
	set_deferred("monitoring", active)


func place() -> void:
	var body := get_parent() as PlayerController
	if body == null or _attack == null:
		return
	var reach := 10.0 + _attack.hitbox_size.x * 0.5
	position = body.facing * reach
	rotation = body.facing.angle()


func poll_hits() -> void:
	if not monitoring or _attack == null:
		return
	for area: Area2D in get_overlapping_areas():
		_try_hit(area)


func _try_hit(area: Area2D) -> void:
	if _attack == null or not monitoring:
		return
	var id := area.get_instance_id()
	if _hit_ids.has(id):
		return
	var target := area.get_parent()
	if target == null or not target.has_method("receive_hit"):
		return
	_hit_ids[id] = true
	var body := get_parent() as PlayerController
	var defense := 0.0
	if target.has_method("get_defense"):
		defense = float(target.get_defense())
	var is_crit := false
	if Run.active:
		is_crit = Run.roll_player_crit(body)
	else:
		is_crit = Damage.roll_crit(body.crit_mode, Damage.player_crit_chance(
			body.weapon.crit_chance_bonus if body.weapon != null else 0.0, 0
		), null)
	var amount := Damage.compute(body.weapon.base_damage, float(body.might), _attack.motion, defense, is_crit)
	amount *= _damage_scale
	var hit_kind := "light"
	if body.state_machine != null and body.state_machine.get("current") != null \
			and str(body.state_machine.get("current").name) == "HeavyAttack":
		hit_kind = "heavy"
	if Run.active:
		var on_ice := false
		if "on_ice" in body:
			on_ice = bool(body.on_ice)
		var target_elite := false
		var def = target.get("definition")
		if def != null and str(def.get("id")) in ["lancer", "bramble_captain", "ice_lance_knight"]:
			target_elite = true
		amount = Run.apply_outgoing_damage(amount, {
			"slot": hit_kind,
			"kind": hit_kind,
			"combo_index": body.attack_combo_index,
			"on_ice": on_ice,
			"target_elite": target_elite,
			"is_proc": false,
		})
		## 重击判定放大（祝福 heavy_size）
		if hit_kind == "heavy":
			var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
			var hs := float(BoonHooks.heavy_hitbox_scale())
			if hs > 1.001 and _shape != null and _attack != null:
				_shape.size = _attack.hitbox_size * hs
		Run.add_resolve(2)
	## is_crit 作为第 4 参传给敌人/木桩；玩家签名不同，敌人侧默认布尔。
	if target is PlayerController:
		target.call("receive_hit", amount, _attack.knockback, body.facing)
	else:
		target.call("receive_hit", amount, _attack.knockback, body.facing, is_crit)
	if Run.active:
		Run.apply_ember_on_hit(target)
		Run.note_echo_hit(target.global_position if target is Node2D else body.global_position)
		preload("res://scripts/items/boon_hooks.gd").on_weapon_hit(body, target, {
			"slot": hit_kind,
			"kind": hit_kind,
			"combo_index": body.attack_combo_index,
			"is_proc": false,
		})
	if is_crit:
		AudioCue.cue("slash")
	var feel := HitFeel.config()
	## 连招递进：2/3 段顿帧与震屏更重，体感「打完一套」。
	var combo_boost := 1.0 + 0.18 * float(clampi(body.attack_combo_index, 0, 2))
	if body.attack_combo_index >= 2:
		combo_boost += 0.12
	Hitstop.request(_attack.hitstop * feel.hitstop_scale * combo_boost)
	HitFeel.combo_hit_feedback(body.attack_combo_index, is_crit)
