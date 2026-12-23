extends RefCounted

## 纪念品目录与开局生效（非 Autoload）。


static var _cache: Dictionary = {}


static func ensure_loaded() -> void:
	if not _cache.is_empty():
		return
	for kid: String in ["keep_starter_leaf", "keep_friend_token", "keep_scar_charm", "keep_grief_band", "keep_victory_charm"]:
		var path := "res://data/keepsakes/%s.tres" % kid
		if ResourceLoader.exists(path):
			_cache[kid] = load(path)


static func get_def(keepsake_id: String) -> Resource:
	ensure_loaded()
	return _cache.get(keepsake_id)


static func all_unlocked() -> Array:
	ensure_loaded()
	var out: Array = []
	for kid: String in _cache.keys():
		if Meta.is_keepsake_unlocked(kid):
			out.append(_cache[kid])
	out.sort_custom(func(a: Resource, b: Resource) -> bool: return str(a.get("id")) < str(b.get("id")))
	return out


static func apply_run_start(run: Node) -> void:
	## 开局修正：HP / 战意 / 劲力等占位。
	var kid := Meta.keepsake_equipped
	if kid == "":
		return
	var def := get_def(kid)
	if def == null:
		return
	var effect := str(def.get("effect_id"))
	var param := float(def.get("param_a"))
	match effect:
		"start_hp":
			var body = run.bound_player() if run.has_method("bound_player") else null
			if body != null:
				body.max_hp = float(body.max_hp) + param
				body.hp = minf(float(body.hp) + param, float(body.max_hp))
		"start_resolve":
			if "resolve" in run:
				run.resolve = mini(100, int(run.resolve) + int(param))
		"meta_might", "start_might":
			if run.has_method("add_stat"):
				run.add_stat("might", int(param))
		"first_room_sigil":
			## 标记：首清房加倍；由 Run 读 Meta.keepsake_equipped 处理
			pass
		_:
			pass


static func clear_run_equip() -> void:
	## 结算清空局内装备的纪念品选择（保留解锁）。
	Meta.keepsake_equipped = ""
	Meta.save()
