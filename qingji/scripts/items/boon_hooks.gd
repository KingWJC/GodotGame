extends RefCounted

## 祝福效果查询（非 Autoload）。不改 Damage.compute；由命中/移速/CD 等钩子读取。
## 二次伤害（DOT/刺环/震地）传 ctx.is_proc=true，不再触发命中类祝福。

const RARITY_SCALE := {
	"common": 1.0,
	"rare": 1.15,
	"epic": 1.3,
	"hero": 1.5,
}

const SLOT_ORDER: Array[String] = ["light", "heavy", "skill0", "skill1", "dash", "limit"]


static func rarity_scale(rarity: String) -> float:
	return float(RARITY_SCALE.get(rarity, 1.0))


static func scaled(boon: Dictionary, base: float) -> float:
	var level := maxi(1, int(boon.get("level", 1)))
	var rarity := str(boon.get("rarity", "common"))
	return base * float(level) * rarity_scale(rarity)


## 加法区 flat（玩家打出，非 proc）。
static func damage_flat(ctx: Dictionary) -> float:
	if bool(ctx.get("is_proc", false)):
		return 0.0
	var total := 0.0
	var slot := str(ctx.get("slot", "light"))
	var combo := int(ctx.get("combo_index", 0))
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		match effect:
			"hit_flat_combo3":
				if slot == "light" and combo == 2:
					total += scaled(boon, float(boon.get("param_a", 6.0)))
			_:
				pass
	return total


## 乘法区：祝福 mult（在遗物 mult 前）。返回连乘因子。总乘区软顶 ×1.8。
static func damage_mult(ctx: Dictionary) -> float:
	var mult := 1.0
	var slot := str(ctx.get("slot", "light"))
	var kind := str(ctx.get("kind", ""))
	var is_elite := bool(ctx.get("target_elite", false))
	var on_ice := bool(ctx.get("on_ice", false))
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		var lv := float(boon.get("level", 1))
		var rs := rarity_scale(str(boon.get("rarity", "common")))
		match effect:
			"heavy_vuln":
				if slot == "heavy" or kind == "heavy":
					mult *= 1.0 + float(boon.get("param_a", 0.12)) * lv * rs
			"elite_bonus":
				if is_elite:
					mult *= 1.0 + float(boon.get("param_a", 0.15)) * lv * rs
			"ice_self_buff":
				if on_ice:
					mult *= 1.0 + float(boon.get("param_a", 0.1)) * lv * rs
			"skill_dmg":
				if slot.begins_with("skill") or kind == "skill":
					mult *= 1.0 + float(boon.get("param_a", 0.1)) * lv * rs
			"limit_ring":
				if slot == "limit" or kind == "limit":
					mult *= 1.0 + float(boon.get("param_a", 0.15)) * lv * rs
			"dash_strike_mult":
				var combo := int(ctx.get("combo_index", 0))
				if slot == "dash" or kind == "dash_strike" or combo == 100:
					mult *= 1.0 + float(boon.get("param_a", 0.2)) * lv * rs
			_:
				pass
	return clampf(mult, 0.05, 1.8)


static func crit_bonus() -> float:
	var bonus := 0.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "crit_bonus":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			bonus += float(boon.get("param_a", 0.04)) * lv * rs
	return bonus


static func move_speed_bonus() -> float:
	var bonus := 0.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "move_speed":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			bonus += float(boon.get("param_a", 0.08)) * lv * rs
	## 总移速加成上限 25%（占位答辩）
	return clampf(bonus, 0.0, 0.25)


static func dash_recharge_delta_seconds() -> float:
	var delta := 0.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "dash_recharge":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			## param_a 为负秒（如 -0.1）
			delta += float(boon.get("param_a", -0.1)) * lv * rs
	## 最多再减 0.35s，禁止把充能减到 0
	return clampf(delta, -0.35, 0.0)


static func heavy_hitbox_scale() -> float:
	var scale := 1.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "heavy_size":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			scale += float(boon.get("param_a", 0.2)) * lv * rs
	return clampf(scale, 1.0, 1.8)


static func charge_time_scale() -> float:
	## <1 更快。下限 0.55。
	var scale := 1.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "charge_accel":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			scale *= maxf(0.7, 1.0 - float(boon.get("param_a", 0.15)) * lv * rs)
	return clampf(scale, 0.55, 1.0)


static func incoming_damage_mult() -> float:
	var reduc := 0.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "incoming_reduc":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			reduc += float(boon.get("param_a", 0.08)) * lv * rs
	reduc = clampf(reduc, 0.0, 0.35)
	return 1.0 - reduc


static func reflect_bonus_pct() -> float:
	var pct := 0.0
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "reflect_bonus":
			var lv := float(boon.get("level", 1))
			var rs := rarity_scale(str(boon.get("rarity", "common")))
			pct += float(boon.get("param_a", 0.1)) * lv * rs
	return clampf(pct, 0.0, 0.4)


## 命中后触发（非 proc）。二次伤害标记 is_proc。
static func on_weapon_hit(body: Node, target: Node, ctx: Dictionary) -> void:
	if body == null or target == null or bool(ctx.get("is_proc", false)):
		return
	var BoonHooks = load("res://scripts/items/boon_hooks.gd")
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		match effect:
			"frost_on_hit":
				if target.has_method("apply_frost_slow"):
					var frames := int(round(scaled(boon, float(boon.get("param_a", 45.0)))))
					target.call("apply_frost_slow", frames)
				elif target is PlayerController:
					pass
				else:
					## 敌人无 frosty：对玩家自己无效；对敌人用 meta 减速占位
					if "frost_slow_frames" in target:
						target.frost_slow_frames = maxi(int(target.frost_slow_frames), int(scaled(boon, 45.0)))
				if target is Node2D:
					preload("res://scripts/combat/boon_fx.gd").play_effect("frost_on_hit", (target as Node2D).global_position)
			"hit_flat_combo3":
				if int(ctx.get("combo_index", 0)) >= 2 and target is Node2D:
					preload("res://scripts/combat/boon_fx.gd").play_effect("hit_flat_combo3", (target as Node2D).global_position)
			_:
				pass
	## 击杀回血在 enemy_died 处理


static func on_enemy_killed(_enemy_id: String) -> void:
	for boon in Run.held_boons():
		if str(boon.get("effect_id", "")) == "on_kill_heal":
			var heal := scaled(boon, float(boon.get("param_a", 4.0)))
			Run.heal_player(heal)
			var body := Run.bound_player()
			if body != null:
				preload("res://scripts/combat/boon_fx.gd").play_effect("on_kill_heal", body.global_position, "+%d" % int(heal))


static func on_dash_end(body: Node) -> void:
	if body == null or not Run.active:
		return
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		if effect == "dash_spike":
			var dmg := scaled(boon, float(boon.get("param_a", 12.0)))
			var radius := float(boon.get("param_b", 48.0))
			Run.deal_proc_damage_around(body.global_position, radius, dmg, body.facing if "facing" in body else Vector2.RIGHT)
			preload("res://scripts/combat/boon_fx.gd").play_effect("dash_spike", body.global_position)
		elif effect == "dash_armor":
			var frames := int(round(scaled(boon, float(boon.get("param_a", 24.0)))))
			if body.has_method("start_invuln_frames"):
				body.call("start_invuln_frames", frames)
			preload("res://scripts/combat/boon_fx.gd").play_effect("dash_armor", body.global_position)


static func on_skill_cast(skill_id: String, body: Node) -> void:
	if body == null:
		return
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		if effect == "skill_frost_burst":
			var dmg := scaled(boon, float(boon.get("param_a", 10.0)))
			Run.deal_proc_damage_around(body.global_position, 64.0, dmg, body.facing if "facing" in body else Vector2.RIGHT)
			preload("res://scripts/combat/boon_fx.gd").play_effect("skill_frost_burst", body.global_position)
		elif effect == "blink_damage" and skill_id == "sk_blink":
			var dmg2 := scaled(boon, float(boon.get("param_a", 15.0)))
			Run.deal_proc_damage_around(body.global_position, 56.0, dmg2, body.facing if "facing" in body else Vector2.RIGHT)
			preload("res://scripts/combat/boon_fx.gd").play_effect("blink_damage", body.global_position)
		elif effect == "skill_dmg":
			preload("res://scripts/combat/boon_fx.gd").play_effect("skill_dmg", body.global_position)


static func on_limit_break(body: Node, base_amount: float) -> void:
	if body == null:
		return
	for boon in Run.held_boons():
		var effect := str(boon.get("effect_id", ""))
		if effect == "limit_ring":
			var extra := base_amount * float(boon.get("param_a", 0.15)) * float(boon.get("level", 1)) * rarity_scale(str(boon.get("rarity", "common")))
			Run.deal_proc_damage_around(body.global_position, float(boon.get("param_b", 96.0)), extra, body.facing if "facing" in body else Vector2.RIGHT)
			preload("res://scripts/combat/boon_fx.gd").play_effect("limit_ring", body.global_position)
		elif effect == "limit_quake":
			var dmg := scaled(boon, float(boon.get("param_a", 20.0)))
			Run.deal_proc_damage_around(body.global_position, 100.0, dmg, Vector2.DOWN)
			preload("res://scripts/combat/boon_fx.gd").play_effect("limit_quake", body.global_position)
