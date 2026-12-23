class_name RelicDef
extends Resource

## rarity: common / rare / epic。叠层上限在 Run 里，不写进这份资源。

@export var id: String = ""
@export var display_name: String = ""
@export var rarity: String = "common"
@export var effect: String = ""
@export var icon: Texture2D
@export_multiline var description: String = ""
@export var short_effect: String = ""
