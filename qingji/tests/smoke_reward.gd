extends Node

const SKILL_CDS: Dictionary = {
	"sk_thrust": 5.0,
	"sk_whirl": 4.0,
	"sk_guard": 8.0,
	"sk_shot": 2.5,
	"sk_roar": 10.0,
	"sk_blink": 5.0,
}

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	_assert_pity()
	_assert_weights()
	_assert_stack_cap()
	_assert_duplicate()
	_assert_skill_cds()
	await _assert_reward_pause_and_effect()
	_assert_hud()
	_finish()


func _assert_pity() -> void:
	Run.start_run(7)
	Run.pity = 0
	for _i in 7:
		var rolled := Run.next_relic_rarity(1)
		if rolled != "common":
			_fail("pity setup roll was %s" % rolled)
	if Run.pity != 7:
		_fail("pity counter expected 7 got %d" % Run.pity)
	var guaranteed := Run.next_relic_rarity(1)
	print("PITY_8 %s AFTER %d" % [guaranteed, Run.pity])
	if guaranteed != "epic" or Run.pity != 0:
		_fail("8th non-epic roll was not a guaranteed epic")


func _assert_weights() -> void:
	Run.pity = 0
	if Run.next_relic_rarity(60) != "common":
		_fail("roll 60 was not common")
	Run.pity = 0
	if Run.next_relic_rarity(61) != "rare":
		_fail("roll 61 was not rare")
	Run.pity = 0
	if Run.next_relic_rarity(90) != "rare":
		_fail("roll 90 was not rare")
	Run.pity = 0
	if Run.next_relic_rarity(91) != "epic" or Run.pity != 0:
		_fail("roll 91 was not epic")
	print("WEIGHTS 60/30/10")


func _assert_stack_cap() -> void:
	Run.start_run(3)
	var stacks := 0
	for _i in 4:
		stacks = Run.add_relic("relic_plume")
	print("STACK_CAP %d" % stacks)
	if stacks != Run.RELIC_STACK_CAP or Run.relic_stacks("relic_plume") != 3:
		_fail("relic stacks expected 3 got %d" % stacks)


func _assert_duplicate() -> void:
	Run.start_run(4)
	var source := load("res://data/skills/sk_thrust.tres") as SkillDef
	var original := source.cooldown_seconds
	Run.grant_skill("sk_thrust", 0)
	var held: SkillDef = Run.skill_slots[0]
	held.cooldown_seconds = 1.0
	if not is_equal_approx(source.cooldown_seconds, original):
		_fail("skill tres was mutated at runtime")


func _assert_skill_cds() -> void:
	Run.start_run(5)
	var body := _make_player()
	body.add_to_group("run_player")
	for skill_id: String in SKILL_CDS:
		Run.grant_skill(skill_id, 0)
		Run.skill_cd_frames[0] = 0
		if not Run.try_cast(0):
			_fail("failed to cast %s" % skill_id)
			continue
		var expected: float = float(SKILL_CDS[skill_id])
		var actual := Run.skill_cooldown_seconds(0)
		print("CD %s %.0f" % [skill_id, actual])
		if not is_equal_approx(actual, expected):
			_fail("%s cd %.3f expected %.1f" % [skill_id, actual, expected])
		var loaded := load("res://data/skills/%s.tres" % skill_id) as SkillDef
		if not is_equal_approx(loaded.cooldown_seconds, expected):
			_fail("%s resource cd changed" % skill_id)


func _assert_reward_pause_and_effect() -> void:
	Run.start_run(9)
	Run.auto_reward = false
	Run.reward_timeout_frames = 4
	var body := _make_player()
	body.add_to_group("run_player")
	if Run.REWARD_TIMEOUT_FRAMES != 600:
		_fail("reward timeout default is not 10s")
	Run.offer_reward([
		{"kind": "stat", "stat": "might", "amount": 2, "title": "劲力 +2"},
		{"kind": "skill", "skill_id": "sk_whirl", "title": "旋斩"},
		{"kind": "relic", "relic_id": "relic_eye", "title": "猎手之眼"},
	])
	if not get_tree().paused or not Run.reward_open:
		_fail("reward did not pause")
	await Run.reward_resolved
	if get_tree().paused or Run.reward_open:
		_fail("reward stayed paused")
	if Run.might != 2 or body.might != 2:
		_fail("default card did not apply might, run=%d player=%d" % [Run.might, body.might])
	Run.offer_reward([
		{"kind": "stat", "stat": "vigor", "amount": 2, "title": "生机 +2"},
		{"kind": "skill", "skill_id": "sk_thrust", "title": "荆棘突刺"},
		{"kind": "relic", "relic_id": "relic_plume", "title": "轻羽"},
	])
	var picker := Run._reward_ui
	if picker == null or picker.get_node_or_null("Card1") == null:
		_fail("reward cards missing")
		Run.choose_reward(1)
	else:
		picker.get_node("Card1").emit_signal("pressed")
	if Run.skill_slots[0] == null or str(Run.skill_slots[0].id) != "sk_thrust":
		_fail("clicked skill card did not equip thrust")
	var base_hp := body.config.base_max_hp if body.config != null else 250.0
	if not is_equal_approx(body.max_hp, base_hp):
		_fail("vigor card was applied by the skill click")
	Run.offer_reward([
		{"kind": "stat", "stat": "vigor", "amount": 2, "title": "生机 +2"},
		{"kind": "skill", "skill_id": "sk_blink", "title": "影步"},
		{"kind": "relic", "relic_id": "relic_greed", "title": "贪婪"},
	])
	Run.choose_reward(0)
	var expected_hp := base_hp + 2.0 * (body.config.vigor_hp_bonus if body.config != null else 20.0)
	if body.max_hp < expected_hp - 0.1 or body.hp < expected_hp - 0.1:
		_fail("vigor +2 did not raise hp, hp=%.1f max=%.1f" % [body.hp, body.max_hp])


func _assert_hud() -> void:
	Run.start_run(11)
	Run.floor = 3
	Run.sigils = 4
	Run.resolve = 40
	Run.might = 3
	Run.vigor = 1
	var body := _make_player()
	body.add_to_group("run_player")
	body.might = Run.might
	body.max_hp = body.config.max_hp_for_vigor(Run.vigor)
	body.hp = 80.0
	Run.grant_skill("sk_guard", 0)
	Run.skill_cd_frames[0] = 120
	Run.grant_skill("sk_shot", 1)
	Run.skill_cd_frames[1] = 60
	var hud := HudView.new()
	add_child(hud)
	hud.refresh()
	if hud.get_node("HpLabel").text != "80/270":
		_fail("hud hp %s" % hud.get_node("HpLabel").text)
	if hud.get_node("ResolveLabel").text != "40/100":
		_fail("hud resolve %s" % hud.get_node("ResolveLabel").text)
	if hud.get_node("SigilLabel").text != "4":
		_fail("hud sigils %s" % hud.get_node("SigilLabel").text)
	if hud.get_node("Skill0Label").text != "2.0" or hud.get_node("Skill1Label").text != "1.0":
		_fail("hud skill cd %s %s" % [hud.get_node("Skill0Label").text, hud.get_node("Skill1Label").text])
	var map_text := str(hud.get_node("MapLabel").text)
	if not map_text.begins_with("B1"):
		_fail("hud map %s" % map_text)
	if int((hud.get_node("HpBar") as ProgressBar).value) != 80:
		_fail("hud hp bar out of sync")
	if int(Run.resolve) != 40 or int(Run.sigils) != 4 or int(Run.floor) != 3:
		_fail("hud source run state changed")


func _make_player() -> PlayerController:
	var existing := Run.bound_player()
	if existing != null:
		return existing
	var body := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	body.position = Vector2(40, 40)
	add_child(body)
	return body


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	get_tree().paused = false
	Run.reward_timeout_frames = Run.REWARD_TIMEOUT_FRAMES
	if _failures.is_empty():
		print("SMOKE REWARD PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
