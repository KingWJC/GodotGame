extends RefCounted

## 对话检索与触发（非 Autoload）。

const NPCS := {
	"npc_friend": {"name": "同族挚友", "portrait": "res://assets/art/portraits/npc_friend.png"},
	"npc_smith": {"name": "武器匠", "portrait": "res://assets/art/portraits/npc_smith.png"},
	"npc_boon": {"name": "祝福使者", "portrait": "res://assets/art/portraits/npc_boon.png"},
	## 阶段2：跨阵营同伴 + 宿敌（营地叙事，不出战；肖像暂复用占位）
	"npc_rock": {"name": "岩山叛离者", "portrait": "res://assets/art/portraits/npc_rock.png"},
	"npc_light": {"name": "出走圣骑", "portrait": "res://assets/art/portraits/npc_light.png"},
	"npc_rival": {"name": "寒霜宿敌", "portrait": "res://assets/art/portraits/npc_rival.png"},
	## 阶段3：中立流浪骑士
	"npc_wanderer": {"name": "流浪骑士", "portrait": "res://assets/art/portraits/npc_wanderer.png"},
}

static var _cache: Array = []


static func ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	var dir := DirAccess.open("res://data/dialogue")
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".tres"):
			var def := load("res://data/dialogue/%s" % name)
			if def != null:
				_cache.append(def)
		name = dir.get_next()
	dir.list_dir_end()


static func npc_info(npc_id: String) -> Dictionary:
	return NPCS.get(npc_id, {"name": npc_id, "portrait": "res://assets/art/ui/icon_stat.png"})


static func pick(npc_id: String, trigger: String) -> Resource:
	ensure_loaded()
	var fallback: Resource = null
	for def in _cache:
		if str(def.get("npc_id")) != npc_id:
			continue
		if str(def.get("trigger")) != trigger:
			continue
		var once := bool(def.get("once"))
		var flag := "dlg_%s" % str(def.get("id"))
		if once and Meta.has_dialogue_flag(flag):
			continue
		return def
	## hub_visit 可回落 first_meet 若未读过
	if trigger == "hub_visit":
		return pick(npc_id, "first_meet")
	return fallback


static func mark_read(def: Resource) -> void:
	if def == null:
		return
	var flag := "dlg_%s" % str(def.get("id"))
	if bool(def.get("once")):
		Meta.set_dialogue_flag(flag, true)
	var unlock := str(def.get("unlock_keepsake"))
	if unlock != "":
		Meta.unlock_keepsake(unlock)
	Meta.bump_affinity(str(def.get("npc_id")), 1)
	Meta.save()


static func apply_choice_flag(raw: String) -> void:
	## choice_*_flag：ending_path=mediate|alone|coexist 或普通 dlg flag。
	if raw == "":
		return
	if raw.begins_with("ending_path="):
		Meta.set_ending_path(raw.trim_prefix("ending_path="))
		return
	Meta.set_dialogue_flag(raw, true)
	if raw == "rival_allied":
		Meta.set_dialogue_flag("story_phase3", true)
	Meta.save()


static func phase2_companions_unlocked() -> bool:
	## 至少通关区2 一次后，营地出现岩山/圣光同伴与宿敌留言。
	return Meta.runs_won >= 1 or Meta.has_dialogue_flag("story_phase2")


static func phase3_unlocked() -> bool:
	return preload("res://scripts/story/letter_catalog.gd").phase3_unlocked()


static func pick_friend_on_enter() -> Resource:
	## 回营自动：通关 / 连死 / 普通死亡 / 路线分歧 / 真相 / 日常。
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	if Meta.last_result == "victory":
		if Meta.runs_won >= 1 and Meta.ending_path == "" and not Meta.has_dialogue_flag("dlg_friend_split"):
			var split := pick("npc_friend", "split")
			if split != null:
				return split
		if Catalog.truth_ready() and not Meta.has_dialogue_flag("dlg_friend_truth"):
			var truth := pick("npc_friend", "truth")
			if truth != null:
				return truth
		var win := pick("npc_friend", "victory")
		if win != null:
			return win
	if Meta.last_result == "death":
		if Meta.consecutive_deaths >= 2:
			var streak := pick("npc_friend", "streak_death")
			if streak != null:
				return streak
		var death := pick("npc_friend", "death")
		if death != null:
			return death
	return pick("npc_friend", "hub_visit")


static func pick_for_npc(npc_id: String) -> Resource:
	## 营地点击 NPC：阶段优先链。
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	match npc_id:
		"npc_friend":
			if Catalog.truth_ready() and not Meta.has_dialogue_flag("dlg_friend_truth"):
				var t := pick("npc_friend", "truth")
				if t != null:
					return t
			if Meta.ending_path == "" and Meta.runs_won >= 1 and not Meta.has_dialogue_flag("dlg_friend_split"):
				var s := pick("npc_friend", "split")
				if s != null:
					return s
			return pick("npc_friend", "hub_visit")
		"npc_rival":
			if phase3_unlocked() and not Meta.has_dialogue_flag("dlg_rival_redemption"):
				var r := pick("npc_rival", "redemption")
				if r != null:
					return r
			return pick("npc_rival", "hub_visit")
		"npc_rock":
			if phase3_unlocked() and not Meta.has_dialogue_flag("dlg_rock_arc"):
				var a := pick("npc_rock", "personal")
				if a != null:
					return a
			return pick("npc_rock", "hub_visit")
		"npc_light":
			if phase3_unlocked() and not Meta.has_dialogue_flag("dlg_light_arc"):
				var b := pick("npc_light", "personal")
				if b != null:
					return b
			return pick("npc_light", "hub_visit")
		"npc_wanderer":
			return pick("npc_wanderer", "hub_visit")
		_:
			return pick(npc_id, "hub_visit")
