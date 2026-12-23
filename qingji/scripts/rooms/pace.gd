extends Resource

## 房间敌人血量倍率与编队。只调数量，不改伤害公式。
## 基础血量仍在 data/enemies。trash_hp_scale=1 时，长剑约 2~4 下清杂兵。
## 战斗房波次数量/间隔占位可调：见 data/rooms/*.tres 的 wave_* / enemies_per_wave_*。

@export var trash_hp_scale: float = 1.0
@export var elite_hp_scale: float = 1.0
@export var elite_id: String = "lancer"
@export var combat_ids: PackedStringArray = PackedStringArray(["bandit", "archer"])
@export var elite_ids: PackedStringArray = PackedStringArray(["lancer", "servant", "bandit"])
## H6 区2 波次池
@export var frost_combat_ids: PackedStringArray = PackedStringArray(["ice_thrall", "frost_archer", "ice_splitter"])
@export var frost_elite_ids: PackedStringArray = PackedStringArray(["ice_lance_knight", "frost_archer", "ice_thrall"])
@export var frost_elite_id: String = "ice_lance_knight"
## 击退抗性参考值（占位）；实际以 EnemyDef.knockback_resist 为准。
@export var elite_knockback_resist: float = 0.4
@export var boss_knockback_resist: float = 0.75
