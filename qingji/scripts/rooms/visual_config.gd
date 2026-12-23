class_name VisualConfig
extends Resource

## 房间氛围参数。占位可调，不散落在逻辑里。

@export var canvas_modulate: Color = Color(0.72, 0.78, 0.92, 1.0)
@export var torch_color: Color = Color(1.0, 0.72, 0.35, 1.0)
@export var torch_energy: float = 0.85
@export var torch_radius: float = 110.0
@export var cool_light_color: Color = Color(0.45, 0.7, 1.0, 1.0)
@export var cool_light_energy: float = 0.55
@export var cool_light_radius: float = 140.0
@export var vignette_strength: float = 0.55
@export var shadow_scale: Vector2 = Vector2(1.1, 0.35)
@export var shadow_modulate: Color = Color(0, 0, 0, 0.35)
@export var shadow_offset: Vector2 = Vector2(0, 10)

## C8 预算（光源/粒子）；超限截断。
@export var max_point_lights: int = 5
@export var max_occluders: int = 12
@export var particle_amount: int = 18
@export var player_light_energy: float = 0.35
@export var player_light_radius: float = 90.0
@export var flicker_amp: float = 0.08
@export var fog_alpha: float = 0.18
@export var ray_alpha: float = 0.12
