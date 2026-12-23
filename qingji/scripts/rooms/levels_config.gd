class_name LevelsConfig
extends Resource

## 局内宝箱/商店/事件/选路占位数值。不改 Meta 解锁价与奖励权重。

@export_group("Treasure")
## 占位：true=开箱给 1 遗物；false=给徽记。
@export var treasure_give_relic: bool = true
@export var treasure_sigil_amount: int = 25

@export_group("Shop")
@export var shop_heal_cost: int = 30
@export var shop_heal_amount: float = 40.0
@export var shop_relic_cost: int = 50
@export var shop_stat_cost: int = 35
@export var shop_stat_amount: int = 1
@export var shop_stat_name: String = "might"

@export_group("Event")
@export var event_heal_amount: float = 50.0
@export var event_risk_hp_cost: float = 30.0
## 占位：风险选项给遗物。
@export var event_risk_gives_relic: bool = true

@export_group("Route")
## 选路默认超时（帧 @60）；10 秒 = 600。
@export var route_timeout_frames: int = 600
