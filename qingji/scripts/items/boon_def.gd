class_name BoonDef
extends Resource

## 祝福（Boon）。运行期 duplicate(true) 后再改 level/rarity。
## slot: light / heavy / skill0 / skill1 / dash / limit
## rarity 字段为「池内底稀有」；实际发放稀有度由 Run 掷骰决定。

@export var id: String = ""
@export var patron_id: String = ""
@export var display_name: String = ""
@export var rarity: String = "common"
@export var max_level: int = 3
@export var slot: String = "light"
@export var effect_id: String = ""
@export var param_a: float = 0.0
@export var param_b: float = 0.0
@export var icon: Texture2D
@export_multiline var description: String = ""
@export var short_effect: String = ""
