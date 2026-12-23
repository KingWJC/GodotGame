extends Node

## H8 叙事 / meta v2：对话、纪念品、信物卡、残信、结局文案、v1 迁移。

var _failures: PackedStringArray = PackedStringArray()
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	await _run()


func _run() -> void:
	_capture_files()
	Meta.wipe_memory()
	## v2 默认字段
	if Meta.SAVE_VERSION != 2:
		_fail("SAVE_VERSION != 2")
	if not Meta.is_keepsake_unlocked("keep_starter_leaf"):
		_fail("starter keepsake missing")
	Meta.equip_keepsake("keep_starter_leaf")
	if Meta.keepsake_equipped != "keep_starter_leaf":
		_fail("equip keepsake failed")
	## 信物卡上限 3
	Meta.sigil = 500
	for cid: String in ["card_vigor", "card_might", "card_dash", "card_resolve"]:
		Meta.try_unlock_sigil_card(cid)
		Meta.equip_sigil_card(cid)
	if Meta.sigil_cards_equipped.size() > Meta.SIGIL_CARD_EQUIP_CAP:
		_fail("sigil card equip over cap %d" % Meta.sigil_cards_equipped.size())
	if Meta.sigil_cards_equipped.size() != Meta.SIGIL_CARD_EQUIP_CAP:
		_fail("expected equip cap fill, got %d" % Meta.sigil_cards_equipped.size())
	## 对话检索
	var Director = preload("res://scripts/story/dialogue_director.gd")
	Director._cache.clear()
	var first = Director.pick("npc_friend", "first_meet")
	if first == null or str(first.get("id")) != "friend_first":
		_fail("friend_first missing")
	Director.mark_read(first)
	if not Meta.has_dialogue_flag("dlg_friend_first"):
		_fail("dialogue flag not set")
	## 残破书信 + 阶段2 信件目录
	var Letter = preload("res://scripts/story/letter_def.gd")
	Letter.mark_read()
	if not Letter.is_read():
		_fail("letter flag")
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	if Catalog.phase2_ids().size() < 8:
		_fail("phase2 letter pool too small")
	Catalog.mark_found("letter_frost_1")
	Catalog.mark_found("letter_rock_1")
	Catalog.mark_found("letter_light_1")
	Catalog.mark_found("letter_wild_1")
	var counts: Dictionary = Catalog.clan_clue_counts()
	for clan: String in ["frost", "rock", "light", "wild"]:
		if int(counts.get(clan, 0)) < 1:
			_fail("clan clue missing %s" % clan)
	## 阶段2 对话：分歧 + 双选字段
	Director._cache.clear()
	var split = Director.pick("npc_friend", "split")
	if split == null or str(split.get("choice_a_flag")) == "" or str(split.get("choice_b_flag")) == "":
		_fail("friend_split choices")
	## 营地三 NPC + 阶段2 同伴（需 runs_won）
	Meta.runs_won = 1
	Meta.set_dialogue_flag("story_phase2", true)
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await get_tree().process_frame
	await get_tree().process_frame
	for n: String in ["NpcFriend", "NpcSmith", "NpcBoon", "LetterBtn", "KeepsakeBtn", "SigilCardBtn"]:
		if hub.get_node_or_null("UI/%s" % n) == null:
			_fail("hub missing %s" % n)
	for n3: String in ["NpcRock", "NpcLight", "NpcRival"]:
		if hub.get_node_or_null("UI/%s" % n3) == null:
			_fail("phase2 hub missing %s" % n3)
	if hub.get_node_or_null("UI/DialoguePanel") == null:
		_fail("DialoguePanel missing")
	## 契约节点仍在
	for n2: String in ["WeaponRack", "SkillStone", "RelicTable", "DepartDoor"]:
		if hub.get_node_or_null("UI/%s" % n2) == null:
			_fail("contract hub node missing %s" % n2)
	hub.queue_free()
	await get_tree().process_frame
	## 结算文案：未选路线回落阶段1；双结局；败北
	Run.end_run()
	Run.skip_result_departure = true
	Run.result_victory = true
	Run.region_index = 2
	Meta.ending_path = ""
	var win_ui := ResultScreen.new()
	add_child(win_ui)
	await get_tree().process_frame
	if not str(win_ui.get_node("UnlockLabel").text).contains("武力难说服"):
		_fail("victory ending text")
	win_ui.queue_free()
	Meta.ending_path = "mediate"
	var med_ui := ResultScreen.new()
	add_child(med_ui)
	await get_tree().process_frame
	if not str(med_ui.get_node("UnlockLabel").text).contains("斡旋"):
		_fail("mediate ending text")
	med_ui.queue_free()
	Meta.ending_path = "alone"
	var alone_ui := ResultScreen.new()
	add_child(alone_ui)
	await get_tree().process_frame
	if not str(alone_ui.get_node("UnlockLabel").text).contains("独行"):
		_fail("alone ending text")
	alone_ui.queue_free()
	## —— 阶段3：真相 / 三结局 / 宿敌 / 流浪骑士 ——
	var Ending = preload("res://scripts/story/ending_resolver.gd")
	if Catalog.phase3_ids().size() < 6:
		_fail("phase3 letter pool")
	Catalog.mark_found("letter_abyss_truth")
	Catalog.mark_read("letter_abyss_truth")
	if not Catalog.truth_ready():
		_fail("truth_ready after abyss letter")
	Meta.ending_path = "mediate"
	Meta.set_dialogue_flag("rival_allied", true)
	if Ending.resolve_id() != "unity":
		_fail("unity resolve got %s" % Ending.resolve_id())
	Meta.ending_path = "coexist"
	if Ending.resolve_id() != "coexist":
		_fail("coexist resolve")
	Meta.ending_path = "alone"
	if Ending.resolve_id() != "wander":
		_fail("wander resolve")
	Run.result_victory = true
	Run.region_index = 2
	Meta.ending_path = "mediate"
	Meta.set_dialogue_flag("rival_allied", true)
	var unity_ui := ResultScreen.new()
	add_child(unity_ui)
	await get_tree().process_frame
	if not str(unity_ui.get_node("UnlockLabel").text).contains("大一统"):
		_fail("unity ending text")
	unity_ui.queue_free()
	Meta.ending_path = "coexist"
	var co_ui := ResultScreen.new()
	add_child(co_ui)
	await get_tree().process_frame
	if not str(co_ui.get_node("UnlockLabel").text).contains("共存"):
		_fail("coexist ending text")
	co_ui.queue_free()
	Director._cache.clear()
	var red = Director.pick("npc_rival", "redemption")
	if red == null or str(red.get("choice_a_flag")) != "rival_allied":
		_fail("rival_redemption")
	Meta.runs_won = 2
	Meta.ending_path = "mediate"
	Meta.set_dialogue_flag("story_phase3", true)
	var hub3 := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub3)
	await get_tree().process_frame
	await get_tree().process_frame
	if hub3.get_node_or_null("UI/NpcWanderer") == null:
		_fail("phase3 wanderer missing")
	hub3.queue_free()
	await get_tree().process_frame
	Run.result_victory = false
	Run.region_index = 1
	var lose_ui := ResultScreen.new()
	add_child(lose_ui)
	await get_tree().process_frame
	if not str(lose_ui.get_node("UnlockLabel").text).contains("挚友"):
		_fail("defeat comfort text")
	lose_ui.queue_free()
	Run.skip_result_departure = false
	## 结算清空纪念品装备
	Meta.equip_keepsake("keep_starter_leaf")
	preload("res://scripts/story/keepsake_catalog.gd").clear_run_equip()
	if Meta.keepsake_equipped != "":
		_fail("keepsake not cleared after run")
	## v1 → v2 迁移
	_write_v1_save()
	Meta.wipe_memory()
	if not Meta.load_save():
		_fail("v1 load failed")
	if Meta.SAVE_VERSION != 2:
		_fail("runtime SAVE_VERSION const")
	## 读入后应已有默认纪念品且旧徽记保留
	if Meta.sigil != 42:
		_fail("v1 sigil lost %d" % Meta.sigil)
	if not Meta.is_keepsake_unlocked("keep_starter_leaf"):
		_fail("v1 migrate keepsake default")
	if typeof(Meta.dialogue_flags) != TYPE_DICTIONARY:
		_fail("dialogue_flags type")
	print("STORY npc_ok letter_ok phase2_ok phase3_ok ending_ok migrate_ok")
	_restore_files()
	_finish()


func _write_v1_save() -> void:
	var payload := JSON.stringify({
		"version": 1,
		"sigil": 42,
		"unlocks": ["sk_shot"],
		"permanent": {"hp": false, "damage": false, "dash": false},
	})
	var f := FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
	f.store_string(payload)
	f.close()


func _capture_files() -> void:
	_had_main = FileAccess.file_exists(Meta.SAVE_PATH)
	_had_bak = FileAccess.file_exists(Meta.BAK_PATH)
	if _had_main:
		_saved_main = FileAccess.get_file_as_string(Meta.SAVE_PATH)
	if _had_bak:
		_saved_bak = FileAccess.get_file_as_string(Meta.BAK_PATH)


func _restore_files() -> void:
	_write_back(Meta.SAVE_PATH, _saved_main, _had_main)
	_write_back(Meta.BAK_PATH, _saved_bak, _had_bak)
	Meta.load_save()


func _write_back(path: String, contents: String, existed: bool) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if not existed:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(contents)
	file.close()


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE STORY PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	print("SMOKE STORY FAIL")
	get_tree().quit(1)
