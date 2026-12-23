extends RefCounted

## 世界观美术真源：五氏族色板 + 区/物映射。玩法仍 Roguelike；此处只管表现。
## 寒霜冷青 · 岩山土黄 · 圣光金白 · 荒野草绿 · 深渊暗紫 · 青棘荆绿。


static func thorn() -> Color:
	return Color(0.35, 0.62, 0.38, 1.0)


static func frost() -> Color:
	return Color(0.55, 0.75, 0.95, 1.0)


static func stone() -> Color:
	return Color(0.78, 0.62, 0.38, 1.0)


static func wild() -> Color:
	return Color(0.45, 0.72, 0.35, 1.0)


static func light() -> Color:
	return Color(0.95, 0.9, 0.65, 1.0)


static func abyss() -> Color:
	return Color(0.45, 0.28, 0.62, 1.0)


static func bronze() -> Color:
	return Color(0.78, 0.62, 0.32, 1.0)


static func clan_of_weapon(weapon_id: String) -> String:
	match weapon_id:
		"sword", "spear":
			return "thorn"
		"dagger":
			return "wild"
		"axe":
			return "stone"
		_:
			return "thorn"


static func clan_of_skill(skill_id: String) -> String:
	match skill_id:
		"sk_shot", "sk_thrust", "sk_whirl", "sk_guard", "sk_roar":
			return "thorn"
		"sk_blink":
			return "wild"
		_:
			return "thorn"


static func clan_of_relic(relic_id: String) -> String:
	match relic_id:
		"relic_thorns", "relic_leech", "relic_echo":
			return "thorn"
		"relic_plume", "relic_eye":
			return "wild"
		"relic_ember", "relic_rage":
			return "abyss"
		"relic_greed":
			return "stone"
		_:
			return "thorn"


static func color_of_clan(clan: String) -> Color:
	match clan:
		"frost":
			return frost()
		"stone":
			return stone()
		"wild":
			return wild()
		"light":
			return light()
		"abyss":
			return abyss()
		_:
			return thorn()


static func region_is_frost() -> bool:
	return Run.active and int(Run.region_index) >= 2


static func chest_texture_path() -> String:
	if region_is_frost():
		return "res://assets/art/props/chest_frost.png"
	return "res://assets/art/props/chest_thorn.png"


static func chest_modulate() -> Color:
	if region_is_frost():
		return Color(0.85, 0.95, 1.15, 1.0)
	return Color(1.05, 1.1, 0.9, 1.0)


static func skill_icon_path(skill_id: String) -> String:
	match skill_id:
		"sk_thrust":
			return "res://assets/art/fx/skill_thrust.png"
		"sk_whirl":
			return "res://assets/art/fx/skill_whirl.png"
		"sk_guard":
			return "res://assets/art/fx/skill_guard.png"
		"sk_shot":
			return "res://assets/art/fx/skill_plant_spike.png"
		"sk_roar":
			return "res://assets/art/fx/skill_circular.png"
		"sk_blink":
			return "res://assets/art/fx/skill_smoke.png"
		_:
			return "res://assets/art/ui/icon_skill.png"
