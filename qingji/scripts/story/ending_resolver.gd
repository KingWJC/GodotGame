extends RefCounted

## 阶段3：结算结局解析（Roguelike）。玩法不变，只改文案键。
## 减负三结局：unity / coexist / wander；未满足则回落阶段2/1。


static func resolve_id() -> String:
	## 仅区2 通关有意义；调用方已保证 victory。
	var path := Meta.ending_path
	if path == "alone":
		return "wander"
	if path == "coexist":
		return "coexist"
	if path == "mediate":
		var Catalog = preload("res://scripts/story/letter_catalog.gd")
		var allied := Meta.has_dialogue_flag("rival_allied")
		if allied and Catalog.truth_ready():
			return "unity"
		## 斡旋但未拼齐真相 / 宿敌未入伙 → 阶段2 软收束
		return "mediate"
	return "default"


static func title_for(ending_id: String, victory: bool, region: int) -> String:
	if not victory:
		return "败北"
	if region < 2:
		return "残垣已清"
	match ending_id:
		"unity":
			return "五族盟约"
		"coexist":
			return "深渊共存"
		"wander":
			return "独行流浪"
		"mediate":
			return "寒霜已破"
		_:
			return "寒霜已破"


static func unlock_text(ending_id: String) -> String:
	match ending_id:
		"unity":
			return "大一统：先祖信物与真相汇聚，宿敌弃刀入伙。\n五氏族暂缔盟约，联手封印深渊本源。徽记已记入营地。"
		"coexist":
			return "共存：不毁灭深渊，而是封印使其可控。\n堕落族人可恢复理智，五族勉强接纳。徽记已记入营地。"
		"wander":
			return "独行流浪：纷争未绝，你拒绝一切荣誉称号。\n带着小队清剿魔物，成为游走四方的传说。徽记已记入营地。"
		"mediate":
			return "斡旋：年轻一辈愿暂同盟，保守派仍敌视。\n浅层深渊可联手——内乱未绝。徽记已记入营地。"
		_:
			return "武力难说服氏族，须继续游历。\n徽记已记入营地 · 挚友等你回来。"
