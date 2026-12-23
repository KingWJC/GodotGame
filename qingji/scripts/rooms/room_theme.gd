extends RefCounted

## 房主题：区1「青棘残垣」荆绿/废墟暖灰；区2「寒霜冰窖」冷青/雪。
## 氏族色板见 scripts/art/setting_palette.gd。

const THEMES: Dictionary = {
	## —— 区1 青棘残垣 ——
	"room_arena": {
		"modulate": Color(0.72, 0.78, 0.68, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "leaf", "props": ["crate", "skull", "pot"],
		"fog": Color(0.45, 0.55, 0.42, 0.16),
	},
	"room_pillars": {
		"modulate": Color(0.62, 0.78, 0.58, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "leaf", "props": ["pot", "scroll", "flower"],
		"fog": Color(0.4, 0.6, 0.42, 0.14),
	},
	"room_corridor": {
		"modulate": Color(0.7, 0.66, 0.58, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "ember", "props": ["skull", "scroll_fire"],
		"fog": Color(0.42, 0.36, 0.32, 0.2),
	},
	"room_elite": {
		"modulate": Color(0.55, 0.68, 0.52, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "leaf", "props": ["skull", "scroll", "crate"],
		"fog": Color(0.35, 0.48, 0.38, 0.2),
	},
	"room_treasure": {
		"modulate": Color(0.78, 0.72, 0.48, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "spark", "props": ["chest", "bag", "scroll"],
		"fog": Color(0.55, 0.5, 0.28, 0.12),
	},
	"room_shop": {
		"modulate": Color(0.8, 0.74, 0.58, 1.0),
		"torch": true, "cool": false, "frost": false,
		"particle": "ember", "props": ["crate", "bag", "pot"],
		"fog": Color(0.55, 0.45, 0.3, 0.12),
	},
	"room_fountain": {
		"modulate": Color(0.65, 0.78, 0.7, 1.0),
		"torch": false, "cool": true, "frost": false,
		"particle": "leaf", "props": ["water", "flower", "mirror"],
		"fog": Color(0.42, 0.62, 0.55, 0.16),
	},
	## 区1 Boss：堕落寒霜统领 → 残垣被霜侵染（保留冷色，道具偏冰）
	"room_boss": {
		"modulate": Color(0.55, 0.62, 0.78, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["scroll_ice", "skull", "mirror"],
		"fog": Color(0.4, 0.5, 0.72, 0.22),
		"phase2_modulate": Color(0.42, 0.48, 0.88, 1.0),
	},
	## H6 寒霜冰窖：独立冷色，非区 1 蓝滤镜。
	"frost_arena": {
		"modulate": Color(0.62, 0.74, 0.92, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["scroll_ice", "mirror", "skull"],
		"fog": Color(0.5, 0.68, 0.92, 0.22),
	},
	"frost_pillars": {
		"modulate": Color(0.58, 0.72, 0.9, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["scroll_ice", "pot", "mirror"],
		"fog": Color(0.48, 0.66, 0.9, 0.2),
	},
	"frost_corridor": {
		"modulate": Color(0.55, 0.68, 0.88, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["skull", "scroll_ice"],
		"fog": Color(0.42, 0.55, 0.82, 0.24),
	},
	"frost_elite": {
		"modulate": Color(0.52, 0.7, 0.98, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["scroll_ice", "mirror", "chest"],
		"fog": Color(0.45, 0.65, 0.98, 0.26),
	},
	"frost_treasure": {
		"modulate": Color(0.7, 0.78, 0.92, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "spark", "props": ["chest", "bag", "scroll_ice"],
		"fog": Color(0.55, 0.7, 0.9, 0.16),
	},
	"frost_shop": {
		"modulate": Color(0.68, 0.76, 0.9, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["crate", "bag", "scroll_ice"],
		"fog": Color(0.5, 0.62, 0.85, 0.14),
	},
	"frost_fountain": {
		"modulate": Color(0.6, 0.78, 0.95, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["water", "mirror", "flower"],
		"fog": Color(0.48, 0.72, 0.95, 0.18),
	},
	"frost_boss": {
		"modulate": Color(0.48, 0.62, 0.95, 1.0),
		"torch": false, "cool": true, "frost": true,
		"particle": "snow", "props": ["scroll_ice", "skull", "mirror"],
		"fog": Color(0.38, 0.52, 0.92, 0.28),
		"phase2_modulate": Color(0.4, 0.55, 1.05, 1.0),
	},
}


static func for_id(room_id: String) -> Dictionary:
	if THEMES.has(room_id):
		return THEMES[room_id]
	return THEMES["room_arena"]


static func prop_path(key: String) -> String:
	match key:
		"crate":
			return "res://assets/art/decor/crate.png"
		"pot":
			return "res://assets/art/decor/pot.png"
		"skull":
			return "res://assets/art/decor/skull.png"
		"scroll":
			return "res://assets/art/decor/scroll.png"
		"scroll_ice":
			return "res://assets/art/props/scroll_ice.png"
		"scroll_fire":
			return "res://assets/art/props/scroll_fire.png"
		"water":
			return "res://assets/art/props/water.png"
		"bag":
			return "res://assets/art/props/bag.png"
		"mirror":
			return "res://assets/art/props/mirror.png"
		"chest":
			## 装饰用区感宝箱；可交互宝箱见 treasure_chest + setting_palette。
			if Run.active and int(Run.region_index) >= 2:
				return "res://assets/art/props/chest_frost.png"
			return "res://assets/art/props/chest_thorn.png"
		"flower":
			return "res://assets/art/props/flower_sheet.png"
		_:
			return "res://assets/art/decor/crate.png"
