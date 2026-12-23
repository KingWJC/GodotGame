class_name Damage
extends RefCounted

## 13 §4.3。暴击基础 5%、1.8 倍；减伤上限 0.6。
## 随机暴击必须由调用方传入 RandomNumberGenerator（来自 Run.seed），这里不调用全局 rand。

const CRIT_CHANCE := 0.05
const CRIT_MULTIPLIER := 1.8
const MITIGATION_CAP := 0.6
const EYE_BONUS_PER_STACK := 0.10


static func crit_chance(bonus: float) -> float:
	return CRIT_CHANCE + bonus


static func player_crit_chance(weapon_bonus: float, eye_stacks: int) -> float:
	return clampf(CRIT_CHANCE + weapon_bonus + EYE_BONUS_PER_STACK * float(eye_stacks), 0.0, 1.0)


## crit_mode: 0 强制不暴、1 强制暴、2 用 rng 掷骰。
static func roll_crit(crit_mode: int, chance: float, rng: RandomNumberGenerator) -> bool:
	if crit_mode == 0:
		return false
	if crit_mode == 1:
		return true
	if rng == null:
		return false
	return rng.randf() < chance


static func compute(base_damage: float, might: float, motion: float, defense: float, is_crit: bool) -> float:
	var crit := CRIT_MULTIPLIER if is_crit else 1.0
	var reduction := 0.0
	if defense > 0.0:
		reduction = minf(defense / (defense + 60.0), MITIGATION_CAP)
	return (base_damage + might * 2.0) * motion * (1.0 + might * 0.03) * crit * (1.0 - reduction)
