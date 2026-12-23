class_name EnemyDef
extends Resource

## 前摇：弓手 0.3s、仆从中途停 0.15s 来自任务；其余近战用 13 §4.2 的下限 0.20s（12 帧），标占位。
## 判定长度、爆炸半径、受击停顿不是硬直表，也是占位。

@export var id: String = ""
@export var display_name: String = ""
@export var max_hp: float = 1.0
@export var damage: float = 1.0
@export var speed: float = 60.0
@export var behavior: String = "bandit"
@export var observe_tag: String = ""
@export var attack: AttackDef
@export var attack_range: float = 40.0
@export var keep_range: float = 0.0
@export var feint_pause_frames: int = 0
@export var explode_delay_frames: int = 0
@export var explode_radius: float = 0.0
@export var combo_count: int = 1
@export var block_ratio: float = 0.0
@export var block_arc_degrees: float = 120.0
## 击退抗性：0=全吃，1=免疫。精英/Boss 在 .tres 里抬高（占位）。
@export var knockback_resist: float = 0.0
## 正面格挡时击退倍率。13 未写，默认 0.25 占位。
@export var block_knockback_scale: float = 0.25
@export var sprite_frames: SpriteFrames
@export var sprite_scale: float = 2.0
