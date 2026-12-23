class_name MovementConfig
extends Resource

## 移动与翻滚参数。写进 data/config/movement.tres，占位可调，不散落在逻辑里。
## 移速、充能、位移、无敌来自 13 §4.1；翻滚持续 0.18s、加速、摩擦来自本阶段任务。

@export var speed: float = 140.0
@export var acceleration: float = 1800.0
@export var friction: float = 2200.0
@export var dash_charges: int = 2
@export var dash_recharge_seconds: float = 0.6
@export var dash_distance: float = 90.0
@export var dash_duration_seconds: float = 0.18
@export var dash_invuln_seconds: float = 0.14
@export var hit_invuln_seconds: float = 0.55
@export var base_max_hp: float = 250.0
@export var vigor_hp_bonus: float = 20.0


func frames_at_60(seconds: float) -> int:
	return maxi(1, roundi(seconds * 60.0))


func max_hp_for_vigor(vigor: int) -> float:
	return base_max_hp + float(vigor) * vigor_hp_bonus
