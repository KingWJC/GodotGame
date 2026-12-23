class_name RoomDef
extends Resource

## 13 §7 房间模板。1 格 = 32px。波次参数占位可调。

@export var id: String = ""
@export var type: String = "combat"
@export var scene: String = ""
@export var width_tiles: int = 40
@export var height_tiles: int = 24
@export var layout: String = "combat"
@export var camera_mode: String = "follow"
@export var wave_min: int = 2
@export var wave_max: int = 4
@export var wave_gap_frames: int = 90
@export var enemies_per_wave_min: int = 2
@export var enemies_per_wave_max: int = 3
@export var pillar_count_min: int = 0
@export var pillar_count_max: int = 0
## H6：区域主题图集；空则用默认青棘 thorn_v2。
@export var tileset_path: String = ""
## 主题键：room_theme / frost_theme。
@export var theme_id: String = ""


func pixel_size() -> Vector2i:
	return Vector2i(width_tiles * 32, height_tiles * 32)
