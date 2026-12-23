extends Node

## H7：祝福池合法、同 seed 确定、升级/槽位、效果钩子、RNG 隔离。

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	_assert_catalog()
	_assert_seed_determinism()
	_assert_upgrade_and_slot()
	_assert_effects()
	_assert_rng_isolation()
	await _assert_reward_ui()
	_assert_no_leak()
	_finish()


func _assert_catalog() -> void:
	Run.start_run(1)
	Run.call("_ensure_catalog")
	var catalog: Dictionary = Run.get("_boon_catalog")
	if catalog == null or catalog.is_empty():
		_fail("boon catalog empty")
		return
	if catalog.size() < 20:
		_fail("boon count %d want >=20" % catalog.size())
	var ids: Dictionary = {}
	for bid: Variant in catalog.keys():
		var def: BoonDef = catalog[bid]
		if def == null:
			_fail("null boon %s" % bid)
			continue
		if def.id == "" or ids.has(def.id):
			_fail("bad/dup id %s" % def.id)
		ids[def.id] = true
		if def.display_name == "" or def.description == "" or def.short_effect == "":
			_fail("empty text %s" % def.id)
		if def.icon == null:
			_fail("missing icon %s" % def.id)
		if def.slot not in ["light", "heavy", "skill0", "skill1", "dash", "limit"]:
			_fail("bad slot %s=%s" % [def.id, def.slot])
		if def.max_level != 3:
			_fail("max_level %s=%d" % [def.id, def.max_level])
	var patrons: Dictionary = Run.get("_patron_catalog")
	if patrons == null or patrons.size() != 4:
		_fail("patron count %s" % str(patrons.size() if patrons else 0))
	print("CATALOG boons=%d patrons=%d" % [catalog.size(), patrons.size() if patrons else 0])


func _assert_seed_determinism() -> void:
	var seq_a: Array = []
	var seq_b: Array = []
	for s in [42, 42]:
		Run.start_run(s)
		var cards: Array = []
		for _i in 5:
			cards.append(Run.roll_boon_card("combat"))
		if s == 42 and seq_a.is_empty():
			seq_a = cards
		else:
			seq_b = cards
	for i in mini(seq_a.size(), seq_b.size()):
		if str(seq_a[i].get("boon_id", "")) != str(seq_b[i].get("boon_id", "")) \
				or str(seq_a[i].get("rarity", "")) != str(seq_b[i].get("rarity", "")):
			_fail("boon roll diverged at %d" % i)
			break
	Run.start_run(7)
	var other := Run.roll_boon_card("combat")
	if str(other.get("boon_id", "")) == "" and str(seq_a[0].get("boon_id", "")) == "":
		_fail("empty boon rolls")
	print("SEED_BOON ok %s/%s" % [str(seq_a[0].get("boon_id", "")), str(seq_a[0].get("rarity", ""))])


func _assert_upgrade_and_slot() -> void:
	Run.start_run(3)
	var r1 := Run.add_boon("thorn_combo", "common")
	if r1 != 1 or Run.boon_in_slot("light").get("level", 0) != 1:
		_fail("add boon failed")
	var r2 := Run.add_boon("thorn_combo", "rare")
	if r2 != 2:
		_fail("upgrade expected 2 got %d" % r2)
	Run.add_boon("thorn_combo", "rare")
	var r4 := Run.add_boon("thorn_combo", "epic")
	if r4 != -1:
		_fail("max level should convert sigils got %d" % r4)
	if Run.sigils < 15:
		_fail("max convert sigils %d" % Run.sigils)
	## 同槽替换
	var before := str(Run.boon_in_slot("light").get("id", ""))
	Run.add_boon("wild_crit", "common")
	var after := str(Run.boon_in_slot("light").get("id", ""))
	if after != "wild_crit" or before == after:
		_fail("slot replace failed %s→%s" % [before, after])
	print("UPGRADE_SLOT ok")


func _assert_effects() -> void:
	Run.start_run(5)
	var body := _make_player()
	body.add_to_group("run_player")
	## 暴击加成（light）
	Run.add_boon("wild_crit", "common")
	var c0 := Damage.player_crit_chance(0.0, 0)
	var c1 := Run.player_crit_chance(body.weapon)
	if c1 <= c0:
		_fail("crit_bonus not applied %.3f→%.3f" % [c0, c1])
	## 移速（skill1）
	Run.add_boon("wild_speed", "common")
	if Run.speed_multiplier() < 1.08:
		_fail("move_speed bonus %.3f" % Run.speed_multiplier())
	## 减伤（skill1 会替换移速祝福——先测完移速再换）
	Run.add_boon("stone_guard", "common")
	var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
	if not is_equal_approx(float(BoonHooks.incoming_damage_mult()), 0.92):
		_fail("incoming_reduc %.3f" % float(BoonHooks.incoming_damage_mult()))
	## flat：三段刺替换 light；proc 跳过祝福
	Run.add_boon("thorn_combo", "common")
	body.attack_combo_index = 2
	var base := 100.0
	var full := Run.apply_outgoing_damage(base, {"slot": "light", "combo_index": 2, "is_proc": false})
	var proc := Run.apply_outgoing_damage(base, {"slot": "light", "combo_index": 2, "is_proc": true})
	if is_equal_approx(full, proc):
		_fail("proc should skip boon flat/mult (full=%.1f proc=%.1f)" % [full, proc])
	if full <= base:
		_fail("boon flat should raise damage %.1f" % full)
	## 遗物眼叠暴击（thorn 已占 light， crit 祝福没了——单独再测 eye）
	Run.start_run(5)
	body = _make_player()
	body.add_to_group("run_player")
	Run.add_boon("wild_crit", "common")
	var c_boon := Run.player_crit_chance(body.weapon)
	Run.add_relic("relic_eye")
	Run.add_relic("relic_ember")
	var c2 := Run.player_crit_chance(body.weapon)
	if c2 <= c_boon:
		_fail("eye+boon crit not stacking")
	print("EFFECTS ok full=%.1f proc=%.1f crit=%.3f" % [full, proc, c2])


func _assert_rng_isolation() -> void:
	## 祝福掷骰不改变 map_hash / 奖励序列
	Run.start_run(42)
	var h0 := Run.map_hash()
	var pity0 := Run.pity
	Run.roll_boon_card("combat")
	Run.roll_boon_card("elite")
	if Run.map_hash() != h0:
		_fail("boon rng mutated map_hash")
	if Run.pity != pity0:
		_fail("boon pity leaked into relic pity")
	## 标准奖励：同 seed 两次 offer 前先对齐 reward_rng
	Run.start_run(11)
	Run.auto_reward = false
	Run.current_room = {"type": "combat"}
	## 强制 boon_rng 不覆盖：把机会压掉？改为记录 reward 后的 pity/relic path
	var r1 := _reward_fingerprint()
	Run.start_run(11)
	Run.auto_reward = false
	Run.current_room = {"type": "combat"}
	var r2 := _reward_fingerprint()
	if r1 != r2:
		_fail("reward fingerprint diverged with boons in pool")
	print("RNG_ISO map=%d reward_fp ok" % h0)


func _reward_fingerprint() -> String:
	## 只看奖励 RNG 消耗后的 relic pity 与 cards 的非 boon 位（boon 覆盖不影响 _reward_rng）
	Run.pity = 0
	Run.boon_pity = 0
	Run._reward_rng.seed = Run.seed + Run.REWARD_RNG_OFFSET
	Run._boon_rng.seed = Run.seed + Run.BOON_RNG_OFFSET
	Run.offer_standard_reward()
	var parts: PackedStringArray = []
	for c in Run.reward_cards:
		var kind := str(c.get("kind", ""))
		if kind == "boon":
			parts.append("boon")
		elif kind == "relic":
			parts.append("relic:%s" % str(c.get("relic_id", "")))
		elif kind == "skill":
			parts.append("skill:%s" % str(c.get("skill_id", "")))
		elif kind == "stat":
			parts.append("stat:%s" % str(c.get("stat", "")))
	var pity_now := Run.pity
	if Run.reward_open:
		Run.choose_reward(0)
	return "%s|pity=%d" % ["/".join(parts), pity_now]


func _assert_reward_ui() -> void:
	Run.start_run(9)
	Run.auto_reward = false
	get_tree().paused = false
	Run.offer_reward([
		{"kind": "stat", "stat": "might", "amount": 2, "title": "劲力 +2"},
		{
			"kind": "boon", "boon_id": "frost_hit", "title": "霜触", "rarity": "rare",
			"slot": "light", "patron_id": "patron_frost", "patron_name": "寒霜",
			"short_effect": "命中叠霜", "level_hint": "",
		},
		{"kind": "relic", "relic_id": "relic_eye", "title": "猎手之眼", "rarity": "rare"},
	])
	if not Run.reward_open:
		_fail("boon reward not open")
	var picker := Run._reward_ui
	if picker == null or picker.get_node_or_null("Card1") == null:
		_fail("Card1 missing for boon")
	else:
		picker.get_node("Card1").emit_signal("pressed")
	await get_tree().process_frame
	var held := Run.boon_in_slot("light")
	if str(held.get("id", "")) != "frost_hit":
		_fail("chose boon not equipped %s" % str(held))
	print("REWARD_UI boon ok")


func _assert_no_leak() -> void:
	Run.start_run(2)
	Run.add_boon("thorn_roll", "common")
	Run.end_run()
	if not Run.held_boons().is_empty():
		_fail("boons leaked after end_run")
	Run.start_run(2)
	if not Run.held_boons().is_empty():
		_fail("boons present at fresh start")
	print("NO_LEAK ok")


func _make_player() -> PlayerController:
	var existing := Run.bound_player()
	if existing != null:
		return existing
	var body := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	body.position = Vector2(40, 40)
	add_child(body)
	return body


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	get_tree().paused = false
	if _failures.is_empty():
		print("SMOKE BOONS PASS")
		get_tree().quit(0)
	else:
		print("SMOKE BOONS FAIL")
		for m in _failures:
			print(" - %s" % m)
		get_tree().quit(1)
