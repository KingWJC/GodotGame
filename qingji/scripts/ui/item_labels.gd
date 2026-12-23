extends RefCounted

## 营地商店中文名/说明：贴合青棘·荒野·岩山·深渊设定（展示层，不改价格）。

const NAMES: Dictionary = {
	"dagger": "荒野双匕",
	"spear": "青棘投矛",
	"axe": "岩山巨斧",
	"sk_shot": "飞棘",
	"sk_whirl": "棘环旋斩",
	"sk_thrust": "荆棘突刺",
	"sk_blink": "荒野影步",
	"sk_guard": "荆棘之盾",
	"sk_roar": "青棘战吼",
	"relic_leech": "吸血棘",
	"relic_ember": "深渊余烬",
	"relic_rage": "战意怒焰",
	"relic_greed": "徽记贪婪",
	"relic_plume": "荒野轻羽",
	"relic_thorns": "荆棘甲",
	"relic_eye": "猎手之眼",
	"relic_echo": "残垣回响",
	"perm_hp": "永久生机",
	"perm_damage": "永久劲力",
	"perm_dash": "永久身法",
}

const DESCS: Dictionary = {
	"dagger": "荒野游侠短刃：更快更短的连段，暴击更高",
	"spear": "青棘中距投矛：细长判定、第三段强击退",
	"axe": "岩山重甲制式：前摇更长、判定更大",
	"sk_shot": "青棘飞棘：远程刺射",
	"sk_whirl": "棘环扫开周身",
	"sk_thrust": "荆棘前突一刺",
	"sk_blink": "荒野影步：短距穿移",
	"sk_guard": "荆棘格挡护体",
	"sk_roar": "青棘战吼：提战意",
	"relic_leech": "青棘遗物：击杀回血",
	"relic_ember": "深渊余烬：命中灼烧",
	"relic_rage": "战意怒焰：战意增益",
	"relic_greed": "岩山商路徽记加成",
	"relic_plume": "荒野轻羽：翻滚充能+1",
	"relic_thorns": "荆棘甲：受击反伤",
	"relic_eye": "荒野猎手：暴击提升",
	"relic_echo": "残垣回响：第三段强化",
	"perm_hp": "局外永久生命",
	"perm_damage": "局外永久伤害",
	"perm_dash": "局外永久移速",
}


static func display_name(item_id: String) -> String:
	return str(NAMES.get(item_id, item_id))


static func description(item_id: String) -> String:
	return str(DESCS.get(item_id, ""))
