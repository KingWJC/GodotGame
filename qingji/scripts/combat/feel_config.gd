class_name FeelConfig
extends Resource

## 打击感参数。全部占位可调，默认保持现有手感（倍率为 1）。

@export var hitstop_scale: float = 1.0
@export var shake_hit: float = 0.42
@export var shake_block: float = 0.22
@export var shake_player_hurt: float = 0.28
@export var trauma_decay: float = 2.2
@export var shake_max_offset: float = 6.0
@export var look_ahead: float = 18.0
@export var follow_lerp: float = 12.0
@export var zoom_punch: float = 0.045
@export var zoom_recover: float = 8.0
@export var flash_frames: int = 6
@export var float_frames: int = 36
@export var float_rise: float = 28.0
@export var ghost_count: int = 3
@export var ghost_alpha: float = 0.4
@export var ghost_life_frames: int = 10
@export var spark_count: int = 5
@export var spark_speed: float = 90.0
@export var slash_scale_1: float = 0.9
@export var slash_scale_2: float = 1.05
@export var slash_scale_3: float = 1.35
@export var sfx_pitch_jitter: float = 0.08
## 重击蓄力 / 前冲 / 击退（占位，可调）。
@export var heavy_charge_seconds: float = 0.6
@export var heavy_charge_mult: float = 1.3
@export var heavy_charge_lock_move: bool = true
@export var heavy_charge_dash_cancel: bool = true
@export var attack_lunge_px: float = 6.0
@export var knockback_decay: float = 1400.0
