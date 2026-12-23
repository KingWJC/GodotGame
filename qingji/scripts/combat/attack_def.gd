class_name AttackDef
extends Resource

## 帧数单位是帧 @60。hitstop 用秒，代码里再换算成帧。
## hitbox_size、knockback 文档没给具体数，tres 里的值是占位，可调。

@export var startup: int = 1
@export var active: int = 1
@export var recovery: int = 1
@export var motion: float = 1.0
@export var knockback: float = 0.0
@export var hitstop: float = 0.05
@export var hitbox_size: Vector2 = Vector2(28, 16)


func total_frames() -> int:
	return startup + active + recovery


func hitstop_frames() -> int:
	return maxi(0, roundi(hitstop * 60.0))
