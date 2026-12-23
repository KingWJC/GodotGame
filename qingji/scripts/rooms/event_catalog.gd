extends RefCounted

## 事件房内容池（≥8）。用 content RNG 抽一条；效果走 Run/玩家现有 API。


static func all_events() -> Array[Dictionary]:
	return [
		{
			"id": "spring_rest",
			"title": "泉边低语",
			"body": "泉水波动。你要安心休整，还是以伤换机？",
			"choice0": "回血休整",
			"choice1": "受伤换遗物",
			"kind": "heal_vs_relic",
		},
		{
			"id": "clan_offering",
			"title": "氏族贡台",
			"body": "残破贡台上还留着徽记。献上祭品，或拿走剩余？",
			"choice0": "献上 15 徽记 → 回血",
			"choice1": "拿走 20 徽记",
			"kind": "offer_vs_take",
		},
		{
			"id": "rival_trace",
			"title": "宿敌足迹",
			"body": "冰霜靴印尚未消散。追上去寻找线索，或避开锋芒？",
			"choice0": "追查（+战意）",
			"choice1": "避开（小额回血）",
			"kind": "resolve_vs_heal",
		},
		{
			"id": "broken_shrine",
			"title": "破损神龛",
			"body": "神龛裂开一道缝。祈求祝福，或敲碎取石？",
			"choice0": "祈求（随机祝福）",
			"choice1": "敲碎（徽记+遗物风险伤）",
			"kind": "boon_vs_loot",
		},
		{
			"id": "merchant_cache",
			"title": "行商藏匿处",
			"body": "箱子上写着「仅限族人」。诚实留下印记，还是撬开？",
			"choice0": "留下印记（+属性）",
			"choice1": "撬开（徽记，可能受伤）",
			"kind": "stat_vs_gamble",
		},
		{
			"id": "echo_well",
			"title": "回声井",
			"body": "井中回响你的名字。倾听旧事，或沉默离开？",
			"choice0": "倾听（发现信件）",
			"choice1": "离开（回血）",
			"kind": "letter_vs_heal",
		},
		{
			"id": "thorn_trial",
			"title": "荆棘试炼",
			"body": "荆条缠住石阶。强行穿过换取锋利，或绕行保全？",
			"choice0": "穿过（劲力+1，受伤）",
			"choice1": "绕行（回血）",
			"kind": "might_pain_vs_heal",
		},
		{
			"id": "frost_mirror",
			"title": "霜面铜镜",
			"body": "铜镜映出另一条路。凝视获得洞察，或砸碎换取遗物？",
			"choice0": "凝视（暴击相关小强化）",
			"choice1": "砸碎（遗物）",
			"kind": "eye_vs_relic",
		},
	]


static func pick(rng: RandomNumberGenerator) -> Dictionary:
	var pool := all_events()
	if pool.is_empty():
		return {}
	var i := rng.randi_range(0, pool.size() - 1)
	return pool[i].duplicate(true)
