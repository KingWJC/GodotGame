class_name SkillDef
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var cooldown_seconds: float = 1.0
@export var damage: float = 0.0
@export var effect: String = ""
@export var radius: float = 40.0
@export var knockback: float = 0.0
@export var duration_seconds: float = 0.0
@export var dash_distance: float = 0.0
@export var icon: Texture2D ## 可选；空则 HUD/商店走 setting_palette.skill_icon_path
