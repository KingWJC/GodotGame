class_name SigilCardDef
extends Resource

## 氏族信物卡（局外解锁/装备，上限 3）。

@export var id: String = ""
@export var display_name: String = ""
@export var cost: int = 50
@export var effect_id: String = ""
@export var param_a: float = 0.0
@export var strength: int = 5 ## 计入局外强度预算（与永久强化合计 ≤25 占位）
@export var icon: Texture2D
@export_multiline var description: String = ""
