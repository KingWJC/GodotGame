class_name WeaponDef
extends Resource

## 双匕「判定短」、巨斧「扇形大 / 第三段击退」的尺寸和击退距离，13 没写死，tres 里标占位。

@export var id: String = ""
@export var display_name: String = ""
@export var base_damage: float = 0.0
@export var crit_chance_bonus: float = 0.0
@export var icon: Texture2D
@export_multiline var description: String = ""
@export var short_effect: String = ""
@export var light_1: AttackDef
@export var light_2: AttackDef
@export var light_3: AttackDef
@export var heavy: AttackDef
@export var limit_break: AttackDef


func light_at(index: int) -> AttackDef:
	match index:
		0:
			return light_1
		1:
			return light_2
		_:
			return light_3


func total_light_frames() -> int:
	return light_1.total_frames() + light_2.total_frames() + light_3.total_frames()
