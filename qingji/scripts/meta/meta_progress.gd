extends Node

## 局外存档 v2。只在解锁、强化和结算入账时写盘，不存局内进度。
## v1→v2：读旧档填默认新字段，不丢徽记/解锁/永久强化。

const SAVE_VERSION := 2
const SAVE_PATH := "user://meta.json"
const BAK_PATH := "user://meta.json.bak"
const TMP_PATH := "user://meta.json.tmp"
const SIGIL_CARD_EQUIP_CAP := 3
const OUTSIDE_STRENGTH_CAP := 25 ## 永久强化 strength + 信物 strength 合计上限（占位）

const CATALOG: Dictionary = {
	"dagger": {"cost": 150, "kind": "weapon", "strength": 0},
	"spear": {"cost": 220, "kind": "weapon", "strength": 0},
	"axe": {"cost": 300, "kind": "weapon", "strength": 0},
	"sk_shot": {"cost": 80, "kind": "skill", "strength": 0},
	"sk_whirl": {"cost": 100, "kind": "skill", "strength": 0},
	"sk_thrust": {"cost": 120, "kind": "skill", "strength": 0},
	"sk_blink": {"cost": 140, "kind": "skill", "strength": 0},
	"sk_guard": {"cost": 160, "kind": "skill", "strength": 0},
	"sk_roar": {"cost": 200, "kind": "skill", "strength": 0},
	"relic_leech": {"cost": 100, "kind": "relic", "strength": 0},
	"relic_ember": {"cost": 110, "kind": "relic", "strength": 0},
	"relic_rage": {"cost": 120, "kind": "relic", "strength": 0},
	"relic_greed": {"cost": 140, "kind": "relic", "strength": 0},
	"relic_plume": {"cost": 170, "kind": "relic", "strength": 0},
	"relic_thorns": {"cost": 180, "kind": "relic", "strength": 0},
	"relic_eye": {"cost": 200, "kind": "relic", "strength": 0},
	"relic_echo": {"cost": 250, "kind": "relic", "strength": 0},
	"relic_momentum": {"cost": 160, "kind": "relic", "strength": 0},
	"relic_second_wind": {"cost": 150, "kind": "relic", "strength": 0},
	"perm_hp": {"cost": 100, "kind": "permanent", "strength": 0},
	"perm_damage": {"cost": 150, "kind": "permanent", "strength": 5},
	"perm_dash": {"cost": 200, "kind": "permanent", "strength": 15},
}

var sigil: int = 0
var unlocks: Dictionary = {}
var permanent: Dictionary = {"hp": false, "damage": false, "dash": false}
var loaded_from_backup: bool = false

## v2 字段
var dialogue_flags: Dictionary = {}
var keepsakes_unlocked: Dictionary = {}
var keepsake_equipped: String = ""
var sigil_cards_unlocked: Dictionary = {}
var sigil_cards_equipped: PackedStringArray = PackedStringArray()
var npc_affinity: Dictionary = {}
var runs_played: int = 0
var runs_won: int = 0
var consecutive_deaths: int = 0
var last_result: String = "" ## death / victory / ""
## 阶段2：路线 ending_path = mediate | alone | ""（未选）
var ending_path: String = ""
## v1.1：开局装备武器（须已解锁；默认长剑）
var weapon_equipped: String = "sword"


const STARTER_UNLOCKS: PackedStringArray = ["sk_shot", "sk_whirl", "sk_thrust"]


func _ready() -> void:
	if not load_save():
		_grant_starter_unlocks()


func is_unlocked(item_id: String) -> bool:
	if item_id == "sword":
		return true
	return bool(unlocks.get(item_id, false))


func has_permanent(node_id: String) -> bool:
	return bool(permanent.get(node_id, false))


func permanent_strength() -> int:
	var total := 0
	if has_permanent("damage"):
		total += 5
	if has_permanent("dash"):
		total += 15
	return total


func sigil_card_strength() -> int:
	_ensure_sigil_catalog()
	var total := 0
	for cid: String in sigil_cards_equipped:
		var def: Resource = _sigil_catalog.get(cid)
		if def != null:
			total += int(def.get("strength"))
	return total


func outside_strength() -> int:
	return permanent_strength() + sigil_card_strength()


func try_purchase(item_id: String) -> bool:
	if not CATALOG.has(item_id):
		return false
	if is_unlocked(item_id) or _permanent_owned(item_id):
		return false
	var entry: Dictionary = CATALOG[item_id]
	var cost := int(entry["cost"])
	var strength := int(entry["strength"])
	if sigil < cost:
		return false
	if outside_strength() + strength > OUTSIDE_STRENGTH_CAP:
		return false
	## 永久强化仍受旧 15 软顶（与既有测兼容），信物另计在 OUTSIDE_STRENGTH_CAP
	if str(entry["kind"]) == "permanent" and permanent_strength() + strength > 15:
		return false
	sigil -= cost
	if str(entry["kind"]) == "permanent":
		permanent[_permanent_key(item_id)] = true
	else:
		unlocks[item_id] = true
		## 新购武器自动装备（可在武器架再切换）。
		if str(entry["kind"]) == "weapon":
			equip_weapon(item_id)
	save()
	return true


func equip_weapon(weapon_id: String) -> bool:
	if weapon_id == "sword" or is_unlocked(weapon_id):
		weapon_equipped = weapon_id
		return true
	return false


func add_sigils(amount: int) -> void:
	if amount <= 0:
		return
	sigil += amount


func has_dialogue_flag(flag: String) -> bool:
	return bool(dialogue_flags.get(flag, false))


func set_dialogue_flag(flag: String, value: bool = true) -> void:
	dialogue_flags[flag] = value


func unlock_keepsake(keepsake_id: String) -> void:
	if keepsake_id == "":
		return
	keepsakes_unlocked[keepsake_id] = true


func is_keepsake_unlocked(keepsake_id: String) -> bool:
	return bool(keepsakes_unlocked.get(keepsake_id, false))


func equip_keepsake(keepsake_id: String) -> bool:
	if keepsake_id != "" and not is_keepsake_unlocked(keepsake_id):
		return false
	keepsake_equipped = keepsake_id
	save()
	return true


func is_sigil_card_unlocked(card_id: String) -> bool:
	return bool(sigil_cards_unlocked.get(card_id, false))


func try_unlock_sigil_card(card_id: String) -> bool:
	_ensure_sigil_catalog()
	if not _sigil_catalog.has(card_id) or is_sigil_card_unlocked(card_id):
		return false
	var def: Resource = _sigil_catalog[card_id]
	var cost := int(def.get("cost"))
	if sigil < cost:
		return false
	sigil -= cost
	sigil_cards_unlocked[card_id] = true
	save()
	return true


func equip_sigil_card(card_id: String) -> bool:
	if not is_sigil_card_unlocked(card_id):
		return false
	if card_id in sigil_cards_equipped:
		return true
	if sigil_cards_equipped.size() >= SIGIL_CARD_EQUIP_CAP:
		return false
	_ensure_sigil_catalog()
	var def: Resource = _sigil_catalog.get(card_id)
	var strength := int(def.get("strength")) if def != null else 0
	if outside_strength() + strength > OUTSIDE_STRENGTH_CAP:
		return false
	sigil_cards_equipped.append(card_id)
	save()
	return true


func unequip_sigil_card(card_id: String) -> void:
	var next := PackedStringArray()
	for cid: String in sigil_cards_equipped:
		if cid != card_id:
			next.append(cid)
	sigil_cards_equipped = next
	save()


func bump_affinity(npc_id: String, amount: int = 1) -> void:
	npc_affinity[npc_id] = int(npc_affinity.get(npc_id, 0)) + amount


func set_ending_path(path: String) -> void:
	ending_path = path
	if path != "":
		set_dialogue_flag("story_phase2", true)
	## 共存/斡旋深化进入阶段3叙事层
	if path == "coexist" or (path == "mediate" and runs_won >= 2):
		set_dialogue_flag("story_phase3", true)
	save()


func note_run_result(victory: bool) -> void:
	runs_played += 1
	if victory:
		runs_won += 1
		consecutive_deaths = 0
		last_result = "victory"
		unlock_keepsake("keep_victory_charm")
		## 阶段2 入口：通关后解锁营地同伴
		set_dialogue_flag("story_phase2", true)
		## 阶段3：已选路线且累计通关≥2
		if ending_path != "" and runs_won >= 2:
			set_dialogue_flag("story_phase3", true)
	else:
		consecutive_deaths += 1
		last_result = "death"
		if consecutive_deaths >= 2:
			unlock_keepsake("keep_grief_band")
	## 挚友首通/首死纪念品
	if victory:
		unlock_keepsake("keep_friend_token")
	else:
		unlock_keepsake("keep_scar_charm")


func save() -> bool:
	var payload := JSON.stringify({
		"version": SAVE_VERSION,
		"sigil": sigil,
		"unlocks": _unlock_list(),
		"permanent": {
			"hp": has_permanent("hp"),
			"damage": has_permanent("damage"),
			"dash": has_permanent("dash"),
		},
		"dialogue_flags": dialogue_flags.duplicate(true),
		"keepsakes_unlocked": _dict_true_keys(keepsakes_unlocked),
		"keepsake_equipped": keepsake_equipped,
		"sigil_cards_unlocked": _dict_true_keys(sigil_cards_unlocked),
		"sigil_cards_equipped": Array(sigil_cards_equipped),
		"npc_affinity": npc_affinity.duplicate(true),
		"runs_played": runs_played,
		"runs_won": runs_won,
		"consecutive_deaths": consecutive_deaths,
		"last_result": last_result,
		"ending_path": ending_path,
		"weapon_equipped": weapon_equipped,
	})
	var tmp := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if tmp == null:
		return false
	tmp.store_string(payload)
	tmp.flush()
	tmp.close()
	if not _read_raw(SAVE_PATH).is_empty():
		var previous := FileAccess.get_file_as_string(SAVE_PATH)
		var bak := FileAccess.open(BAK_PATH, FileAccess.WRITE)
		if bak == null:
			return false
		bak.store_string(previous)
		bak.flush()
		bak.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	var renamed := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(TMP_PATH),
		ProjectSettings.globalize_path(SAVE_PATH)
	)
	return renamed == OK


func load_save() -> bool:
	loaded_from_backup = false
	var data := _read_payload(SAVE_PATH)
	if data.is_empty() and FileAccess.file_exists(BAK_PATH):
		data = _read_payload(BAK_PATH)
		loaded_from_backup = not data.is_empty()
	if data.is_empty():
		return false
	_apply(data)
	## 读到 v1 则迁移写回 v2（不丢数据）
	if int(data.get("version", 1)) < SAVE_VERSION:
		save()
	return true


func wipe_memory() -> void:
	sigil = 0
	unlocks.clear()
	permanent = {"hp": false, "damage": false, "dash": false}
	loaded_from_backup = false
	dialogue_flags.clear()
	keepsakes_unlocked.clear()
	keepsake_equipped = ""
	sigil_cards_unlocked.clear()
	sigil_cards_equipped = PackedStringArray()
	npc_affinity.clear()
	runs_played = 0
	runs_won = 0
	consecutive_deaths = 0
	last_result = ""
	ending_path = ""
	weapon_equipped = "sword"
	## 内存清空后仍保留默认可选纪念品；技能解锁仅首启 _grant_starter_unlocks。
	keepsakes_unlocked["keep_starter_leaf"] = true


func _grant_starter_unlocks() -> void:
	for skill_id: String in STARTER_UNLOCKS:
		unlocks[skill_id] = true
	## 默认解锁基础纪念品
	keepsakes_unlocked["keep_starter_leaf"] = true


func _permanent_owned(item_id: String) -> bool:
	if not str(CATALOG[item_id]["kind"]) == "permanent":
		return false
	return has_permanent(_permanent_key(item_id))


func _permanent_key(item_id: String) -> String:
	return item_id.trim_prefix("perm_")


func _unlock_list() -> Array:
	var ids: Array = []
	for item_id: String in unlocks:
		if bool(unlocks[item_id]):
			ids.append(item_id)
	ids.sort()
	return ids


func _dict_true_keys(src: Dictionary) -> Array:
	var ids: Array = []
	for k: Variant in src.keys():
		if bool(src[k]):
			ids.append(str(k))
	ids.sort()
	return ids


func _read_raw(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	var data = parser.get_data()
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data


func _read_payload(path: String) -> Dictionary:
	var data := _read_raw(path)
	if data.is_empty():
		return {}
	var ver := int(data.get("version", -1))
	if ver != 1 and ver != SAVE_VERSION:
		return {}
	return data


func _apply(data: Dictionary) -> void:
	sigil = int(data.get("sigil", 0))
	unlocks.clear()
	var listed: Array = data.get("unlocks", [])
	for item_id in listed:
		unlocks[str(item_id)] = true
	var flags: Dictionary = data.get("permanent", {})
	permanent = {
		"hp": bool(flags.get("hp", false)),
		"damage": bool(flags.get("damage", false)),
		"dash": bool(flags.get("dash", false)),
	}
	## v2 字段（v1 缺省）
	dialogue_flags = {}
	var df = data.get("dialogue_flags", {})
	if typeof(df) == TYPE_DICTIONARY:
		for k: Variant in df.keys():
			dialogue_flags[str(k)] = bool(df[k])
	keepsakes_unlocked = {}
	for kid in data.get("keepsakes_unlocked", []):
		keepsakes_unlocked[str(kid)] = true
	if keepsakes_unlocked.is_empty():
		keepsakes_unlocked["keep_starter_leaf"] = true
	keepsake_equipped = str(data.get("keepsake_equipped", ""))
	sigil_cards_unlocked = {}
	for cid in data.get("sigil_cards_unlocked", []):
		sigil_cards_unlocked[str(cid)] = true
	sigil_cards_equipped = PackedStringArray()
	for cid2 in data.get("sigil_cards_equipped", []):
		sigil_cards_equipped.append(str(cid2))
	npc_affinity = {}
	var af = data.get("npc_affinity", {})
	if typeof(af) == TYPE_DICTIONARY:
		for nk: Variant in af.keys():
			npc_affinity[str(nk)] = int(af[nk])
	runs_played = int(data.get("runs_played", 0))
	runs_won = int(data.get("runs_won", 0))
	consecutive_deaths = int(data.get("consecutive_deaths", 0))
	last_result = str(data.get("last_result", ""))
	ending_path = str(data.get("ending_path", ""))
	var we := str(data.get("weapon_equipped", "sword"))
	if we == "sword" or bool(unlocks.get(we, false)):
		weapon_equipped = we
	else:
		weapon_equipped = "sword"


var _sigil_catalog: Dictionary = {}


func _ensure_sigil_catalog() -> void:
	if not _sigil_catalog.is_empty():
		return
	for cid: String in ["card_vigor", "card_might", "card_dash", "card_sigil", "card_resolve"]:
		var path := "res://data/sigil_cards/%s.tres" % cid
		if ResourceLoader.exists(path):
			_sigil_catalog[cid] = load(path)
