extends Node

var _failures: PackedStringArray = PackedStringArray()
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	_run()


func _run() -> void:
	_capture_files()
	Meta.wipe_memory()
	print("POOL_BEFORE %s | %s" % [_join(Run.available_weapon_ids()), _join(Run.available_skill_ids())])
	Meta.sigil = 800
	if not Meta.save():
		_fail("save failed")
	Meta.sigil = 1
	Meta.unlocks.clear()
	if not Meta.load_save():
		_fail("load failed")
	if Meta.sigil != 800 or Meta.loaded_from_backup:
		_fail("memory change was not restored from main, sigil=%d bak=%s" % [Meta.sigil, str(Meta.loaded_from_backup)])
	if not Meta.try_purchase("dagger") or not Meta.try_purchase("sk_shot"):
		_fail("purchase failed")
	Meta.wipe_memory()
	if not Meta.load_save():
		_fail("reload after wipe failed")
	if not Meta.is_unlocked("dagger") or not Meta.is_unlocked("sk_shot"):
		_fail("unlock did not survive reload")
	print("POOL_AFTER %s | %s" % [_join(Run.available_weapon_ids()), _join(Run.available_skill_ids())])
	var main := FileAccess.open(Meta.SAVE_PATH, FileAccess.WRITE)
	if main == null:
		_fail("could not corrupt main save")
	else:
		main.store_string("NOT_JSON")
		main.close()
		if not Meta.load_save() or not Meta.loaded_from_backup:
			_fail("corrupt main did not fall back to bak")
		print("BAK_RESTORE sigil=%d dagger=%s sk_shot=%s" % [Meta.sigil, str(Meta.is_unlocked("dagger")), str(Meta.is_unlocked("sk_shot"))])
		if Meta.sigil != 650 or not Meta.is_unlocked("dagger") or Meta.is_unlocked("sk_shot"):
			_fail("bak was not the previous good save, sigil=%d" % Meta.sigil)
	## v1.1：投矛可购、进武器池、装备字段
	Meta.sigil = 500
	if not Meta.try_purchase("spear"):
		_fail("spear purchase failed")
	if not Meta.is_unlocked("spear") or str(Meta.weapon_equipped) != "spear":
		_fail("spear unlock/equip")
	if not Run.available_weapon_ids().has("spear"):
		_fail("spear not in available_weapon_ids")
	print("SPEAR_UNLOCK ok equipped=%s pool=%s" % [Meta.weapon_equipped, _join(Run.available_weapon_ids())])
	print("SAVE %s" % Meta.SAVE_PATH)
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	if hub.get_node_or_null("UI/WeaponRack") == null or hub.get_node_or_null("UI/SkillStone") == null:
		_fail("hub stations missing")
	if hub.get_node_or_null("UI/RelicTable") == null or hub.get_node_or_null("UI/DepartDoor") == null:
		_fail("hub door or relic table missing")
	if hub.get_node_or_null("Player") == null:
		_fail("hub player missing")
	hub._open_shop("weapon")
	hub._open_shop("skill")
	hub._open_shop("relic")
	## v2 字段契约
	if Meta.SAVE_VERSION != 2:
		_fail("meta SAVE_VERSION not 2")
	for key: String in ["dialogue_flags", "keepsakes_unlocked", "keepsake_equipped", "sigil_cards_unlocked", "sigil_cards_equipped", "npc_affinity"]:
		if not key in Meta:
			_fail("meta missing v2 field %s" % key)
	if typeof(Meta.dialogue_flags) != TYPE_DICTIONARY:
		_fail("dialogue_flags")
	if typeof(Meta.keepsakes_unlocked) != TYPE_DICTIONARY:
		_fail("keepsakes_unlocked")
	if typeof(Meta.npc_affinity) != TYPE_DICTIONARY:
		_fail("npc_affinity")
	if Meta.SIGIL_CARD_EQUIP_CAP != 3:
		_fail("sigil card cap")
	## 写盘应含 version 2
	Meta.save()
	var raw := FileAccess.get_file_as_string(Meta.SAVE_PATH)
	if not raw.contains("\"version\":2") and not raw.contains("\"version\": 2"):
		_fail("saved json missing version 2")
	hub.queue_free()
	_restore_files()
	_finish()


func _join(ids: Array[String]) -> String:
	if ids.is_empty():
		return "(none)"
	return ",".join(ids)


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
	var tmp := ProjectSettings.globalize_path(Meta.TMP_PATH)
	if FileAccess.file_exists(Meta.TMP_PATH):
		DirAccess.remove_absolute(tmp)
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
		print("SMOKE META PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
