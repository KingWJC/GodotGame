extends RefCounted

## 阶段2：氏族碎片线索（信件档案）。阶段1 残信仍保留为 letter_torn。
## 玩法 RNG 不用于展示；发现顺序用 content RNG。


const LETTERS: Array = [
	{
		"id": "letter_torn",
		"clan": "shadow",
		"title": "残破书信",
		"body": "……勿再拖延。让青棘与寒霜先咬住彼此，岩山会跟上。\n金币已备好，签字的人不必现身。\n——（余下字迹被火燎去）",
		"phase": 1,
	},
	{
		"id": "letter_frost_1",
		"clan": "frost",
		"title": "寒霜边境札记",
		"body": "长辈说「青棘先动手」。可我夜里听见贵族帐里有第三种口音……\n他们谈的不是复仇，是「让两边都耗干」。",
		"phase": 2,
	},
	{
		"id": "letter_frost_2",
		"clan": "frost",
		"title": "寒霜年轻骑士的私信",
		"body": "若有人愿意停战，我愿递话。只怕刀先落在我脖子上。\n——R",
		"phase": 2,
	},
	{
		"id": "letter_rock_1",
		"clan": "rock",
		"title": "岩山工事残页",
		"body": "要塞只守自家门。外界再燃，也与我们无关——\n（页角另笔）「无关？那金币是谁送的？」",
		"phase": 2,
	},
	{
		"id": "letter_rock_2",
		"clan": "rock",
		"title": "叛离岩山者留言",
		"body": "我不当石墙了。墙后死人听不见求援。\n若你还要走斡旋路，我在营地等。",
		"phase": 2,
	},
	{
		"id": "letter_light_1",
		"clan": "light",
		"title": "圣光教谕摘抄",
		"body": "凡染深渊气者，无论血脉，皆当灭净。\n青棘亦在名单。怜悯留给「干净」的人。",
		"phase": 2,
	},
	{
		"id": "letter_light_2",
		"clan": "light",
		"title": "出走圣骑的医笺",
		"body": "高层要灭，底层在救。我带走一箱草药，不再回修道院。\n伤员不问氏族。",
		"phase": 2,
	},
	{
		"id": "letter_wild_1",
		"clan": "wild",
		"title": "荒野游侠传单",
		"body": "别来管我们。大氏族的旗帜只会招来税与坟。\n可若深渊真在挑拨……那就另说。",
		"phase": 2,
	},
	{
		"id": "letter_wild_2",
		"clan": "wild",
		"title": "林边目击",
		"body": "同一使者，半月内出入寒霜与圣光营地。面具不同，靴印一样。",
		"phase": 2,
	},
	## —— 阶段3：先辈封存 + 深渊本源真相 ——
	{
		"id": "letter_thorn_legacy",
		"clan": "thorn",
		"title": "青棘先辈残卷",
		"body": "族灭不是偶然。有人在五个氏族的耳边同时吹风。\n记住：唇亡齿寒。内斗，只让深渊渔利。",
		"phase": 3,
	},
	{
		"id": "letter_frost_3",
		"clan": "frost",
		"title": "寒霜封存档案",
		"body": "先辈曾记下「第三使者」却被高层涂黑。\n仇恨是种子，金币是水——播种者从不露面。",
		"phase": 3,
	},
	{
		"id": "letter_rock_3",
		"clan": "rock",
		"title": "岩山密窖刻文",
		"body": "守门百年，门外死人。有人说这叫中立。\n刻文末行：中立，也曾被买过。",
		"phase": 3,
	},
	{
		"id": "letter_light_3",
		"clan": "light",
		"title": "圣光禁典残页",
		"body": "净化名单上有青棘，也有「知情者」。\n知情者写过：深渊编织谎言，比腐蚀刀锋更毒。",
		"phase": 3,
	},
	{
		"id": "letter_wild_3",
		"clan": "wild",
		"title": "荒野口述录",
		"body": "我们不信大旗。可靴印不会撒谎。\n同一个影子，走遍五族边界。",
		"phase": 3,
	},
	{
		"id": "letter_abyss_truth",
		"clan": "abyss",
		"title": "深渊本源残录",
		"body": "堕落氏族曾自愿献祭换力。深渊不止腐蚀——它持续散布仇恨，\n让四大正统自相残杀。先辈知情，高层封存。\n五族本是唇亡齿寒；内斗，只让深渊渔利。",
		"phase": 3,
	},
]


static func by_id(letter_id: String) -> Dictionary:
	for L in LETTERS:
		if str(L.get("id")) == letter_id:
			return L
	return {}


static func all_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for L in LETTERS:
		out.append(str(L.get("id")))
	return out


static func phase2_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for L in LETTERS:
		if int(L.get("phase", 1)) == 2:
			out.append(str(L.get("id")))
	return out


static func phase3_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for L in LETTERS:
		if int(L.get("phase", 1)) == 3:
			out.append(str(L.get("id")))
	return out


static func ids_for_phase(phase: int) -> PackedStringArray:
	var out := PackedStringArray()
	for L in LETTERS:
		if int(L.get("phase", 1)) == phase:
			out.append(str(L.get("id")))
	return out


static func found_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in all_ids():
		if Meta.has_dialogue_flag("letter_found_%s" % id) or (id == "letter_torn" and Meta.has_dialogue_flag("letter_torn_found")):
			out.append(id)
	## 读过也算发现
	for id2: String in all_ids():
		if Meta.has_dialogue_flag("letter_read_%s" % id2) or (id2 == "letter_torn" and Meta.has_dialogue_flag("letter_torn_read")):
			if not out.has(id2):
				out.append(id2)
	return out


static func mark_found(letter_id: String) -> void:
	if letter_id == "letter_torn":
		Meta.set_dialogue_flag("letter_torn_found", true)
	else:
		Meta.set_dialogue_flag("letter_found_%s" % letter_id, true)
	Meta.save()


static func mark_read(letter_id: String) -> void:
	if letter_id == "letter_torn":
		Meta.set_dialogue_flag("letter_torn_read", true)
	else:
		Meta.set_dialogue_flag("letter_read_%s" % letter_id, true)
	Meta.save()


static func is_read(letter_id: String) -> bool:
	if letter_id == "letter_torn":
		return Meta.has_dialogue_flag("letter_torn_read")
	return Meta.has_dialogue_flag("letter_read_%s" % letter_id)


static func _undiscovered(ids: PackedStringArray) -> PackedStringArray:
	var pool := PackedStringArray()
	for id: String in ids:
		if Meta.has_dialogue_flag("letter_found_%s" % id) or Meta.has_dialogue_flag("letter_read_%s" % id):
			continue
		if id == "letter_torn" and (Meta.has_dialogue_flag("letter_torn_found") or Meta.has_dialogue_flag("letter_torn_read")):
			continue
		pool.append(id)
	return pool


static func try_discover_from_chest(rng: RandomNumberGenerator) -> String:
	## 优先阶段1残信 → 阶段2池 →（阶段3已解锁）阶段3池。
	if not Meta.has_dialogue_flag("letter_torn_found") and not Meta.has_dialogue_flag("letter_torn_read"):
		mark_found("letter_torn")
		return "letter_torn"
	var pool: PackedStringArray = _undiscovered(phase2_ids())
	if pool.is_empty() and phase3_unlocked():
		pool = _undiscovered(phase3_ids())
	if pool.is_empty():
		return ""
	var pick := pool[rng.randi_range(0, pool.size() - 1)]
	mark_found(pick)
	return pick


static func phase3_unlocked() -> bool:
	## 已选路线且至少通关 2 次，或显式 flag。
	if Meta.has_dialogue_flag("story_phase3"):
		return true
	return Meta.ending_path != "" and Meta.runs_won >= 2


static func truth_ready() -> bool:
	## 读过深渊本源残录，或四氏族阶段3先辈信各至少发现 1 + 青棘残卷。
	if is_read("letter_abyss_truth") or Meta.has_dialogue_flag("letter_found_letter_abyss_truth"):
		return true
	var need: PackedStringArray = PackedStringArray([
		"letter_thorn_legacy", "letter_frost_3", "letter_rock_3", "letter_light_3", "letter_wild_3",
	])
	for id: String in need:
		if not (Meta.has_dialogue_flag("letter_found_%s" % id) or is_read(id)):
			return false
	return true


static func clan_clue_counts() -> Dictionary:
	## 每氏族已发现线索数（阶段2/3 验收用）。
	var counts := {"frost": 0, "rock": 0, "light": 0, "wild": 0, "thorn": 0, "abyss": 0}
	for id: String in found_ids():
		var L: Dictionary = by_id(id)
		var clan := str(L.get("clan", ""))
		if counts.has(clan):
			counts[clan] = int(counts[clan]) + 1
	return counts
