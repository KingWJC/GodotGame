class_name PatronDef
extends Resource

## 阵营（Patron）。图标/主题色供奖励卡与 HUD。

@export var id: String = ""
@export var display_name: String = ""
@export var theme_color: Color = Color(0.7, 0.8, 0.9, 1.0)
@export var icon: Texture2D
@export_multiline var description: String = ""
