class_name KeepsakeDef
extends Resource

## 纪念品：每局出发前选 1 个；结算清空。

@export var id: String = ""
@export var display_name: String = ""
@export var effect_id: String = ""
@export var param_a: float = 0.0
@export var unlock_flag: String = "" ## dialogue/meta flag 解锁条件
@export var icon: Texture2D
@export_multiline var description: String = ""
