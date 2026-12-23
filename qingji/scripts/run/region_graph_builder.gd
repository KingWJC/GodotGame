class_name RegionGraphBuilder
extends RefCounted

## 从独立 map RNG 生成区域有向无环图（doc/21 §3）。
## 输出结构：
## {
##   "region_id": String,
##   "entrance_id": String,
##   "boss_id": String,
##   "nodes": { id: {id,type,scene,reward_preview,depth} },
##   "edges": [ {from,to,label} ],
##   "outs": { id: [to,...] },  # 字典序
##   "ins": { id: [from,...] },
## }


static func build(def: RegionDef, map_rng: RandomNumberGenerator) -> Dictionary:
	var types: Array[String] = _quota_types(def, map_rng)
	var n: int = types.size()
	var ids: Array[String] = []
	for i in n:
		ids.append("n%d" % i)

	var nodes: Dictionary = {}
	for i in n:
		var t: String = types[i]
		nodes[ids[i]] = {
			"id": ids[i],
			"type": t,
			"scene": def.scene_for(t, map_rng),
			"reward_preview": _preview_for(t),
			"depth": i,
			"index": i,
		}

	var edges: Array = _build_edges(ids, types, map_rng)
	_ensure_shop_before_boss(ids, types, edges, map_rng)
	_ensure_connectivity(ids, types, edges, map_rng)

	var outs: Dictionary = {}
	var ins: Dictionary = {}
	for id in ids:
		outs[id] = []
		ins[id] = []
	for e in edges:
		var a: String = str(e["from"])
		var b: String = str(e["to"])
		if not (outs[a] as Array).has(b):
			(outs[a] as Array).append(b)
		if not (ins[b] as Array).has(a):
			(ins[b] as Array).append(a)
	for id in ids:
		(outs[id] as Array).sort()
		(ins[id] as Array).sort()

	# 重建边列表（规范化）
	var norm_edges: Array = []
	for id in ids:
		for to_id in outs[id]:
			norm_edges.append({"from": id, "to": to_id, "label": str((nodes[to_id] as Dictionary).get("reward_preview", ""))})

	return {
		"region_id": def.id,
		"display_name": def.display_name,
		"entrance_id": ids[0],
		"boss_id": ids[n - 1],
		"nodes": nodes,
		"edges": norm_edges,
		"outs": outs,
		"ins": ins,
		"node_ids": ids,
	}


static func validate(graph: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	var nodes: Dictionary = graph.get("nodes", {})
	var outs: Dictionary = graph.get("outs", {})
	var ins: Dictionary = graph.get("ins", {})
	var entrance: String = str(graph.get("entrance_id", ""))
	var boss: String = str(graph.get("boss_id", ""))
	if not nodes.has(entrance):
		errors.append("missing entrance")
	if not nodes.has(boss):
		errors.append("missing boss")
	var boss_count := 0
	var elite_ids: Array[String] = []
	var shop_ids: Array[String] = []
	for id in nodes.keys():
		var t: String = str((nodes[id] as Dictionary).get("type", ""))
		if t == "boss":
			boss_count += 1
		if t == "elite":
			elite_ids.append(str(id))
		if t == "shop":
			shop_ids.append(str(id))
		if t == "boss" and (outs.get(id, []) as Array).size() != 0:
			errors.append("boss has outbound")
	if boss_count != 1:
		errors.append("boss_count=%d" % boss_count)
	# 精英不相邻
	for e in elite_ids:
		for to_id in outs.get(e, []):
			if str((nodes[to_id] as Dictionary).get("type", "")) == "elite":
				errors.append("elite adjacent %s->%s" % [e, to_id])
	# Boss 入边邻接至少 1 个 shop/fountain（doc/21）
	var boss_ins: Array = ins.get(boss, [])
	var pre_ok := false
	var has_shop_or_fountain := false
	for id in nodes.keys():
		var t0: String = str((nodes[id] as Dictionary).get("type", ""))
		if t0 == "shop" or t0 == "fountain":
			has_shop_or_fountain = true
			break
	for pred in boss_ins:
		var pt: String = str((nodes[pred] as Dictionary).get("type", ""))
		if pt == "shop" or pt == "fountain":
			pre_ok = true
			break
	if not has_shop_or_fountain:
		errors.append("no shop/fountain")
	elif not pre_ok:
		errors.append("boss predecessor missing shop/fountain")
	# 全可达
	var reach: Dictionary = {}
	_dfs_mark(outs, entrance, reach)
	for id in nodes.keys():
		if not reach.has(id):
			errors.append("unreachable %s" % id)
		if id != boss and not _can_reach(outs, str(id), boss) and str(id) != entrance:
			# 入口以外的节点应能走到 boss（允许入口通过中继）
			if not _can_reach(outs, entrance, boss):
				errors.append("no path entrance->boss")
	if not _can_reach(outs, entrance, boss):
		errors.append("entrance cannot reach boss")
	# 无入边的非入口
	for id in nodes.keys():
		if str(id) == entrance:
			continue
		if (ins.get(id, []) as Array).is_empty():
			errors.append("orphan in %s" % id)
	return errors


static func canonical(graph: Dictionary) -> String:
	## 稳定序列化：节点按 id 排序，边按 from,to
	var nodes: Dictionary = graph.get("nodes", {})
	var ids: Array = nodes.keys()
	ids.sort()
	var parts: PackedStringArray = PackedStringArray()
	parts.append("R=%s" % str(graph.get("region_id", "")))
	for id in ids:
		var n: Dictionary = nodes[id]
		parts.append("%s:%s:%s" % [id, str(n.get("type", "")), str(n.get("scene", "")).get_file()])
	var edge_keys: Array = []
	for e in graph.get("edges", []):
		edge_keys.append("%s>%s" % [str(e.get("from", "")), str(e.get("to", ""))])
	edge_keys.sort()
	for ek in edge_keys:
		parts.append(ek)
	return "|".join(parts)


static func hash_of(graph: Dictionary) -> int:
	return int(hash(canonical(graph)))


static func outs_of(graph: Dictionary, node_id: String) -> Array:
	var outs: Dictionary = graph.get("outs", {})
	var arr: Array = outs.get(node_id, [])
	var copy: Array = arr.duplicate()
	copy.sort()
	return copy


static func node_type(graph: Dictionary, node_id: String) -> String:
	var nodes: Dictionary = graph.get("nodes", {})
	if not nodes.has(node_id):
		return ""
	return str((nodes[node_id] as Dictionary).get("type", ""))


static func node_scene(graph: Dictionary, node_id: String) -> String:
	var nodes: Dictionary = graph.get("nodes", {})
	if not nodes.has(node_id):
		return ""
	return str((nodes[node_id] as Dictionary).get("scene", ""))


static func node_preview(graph: Dictionary, node_id: String) -> String:
	var nodes: Dictionary = graph.get("nodes", {})
	if not nodes.has(node_id):
		return ""
	return str((nodes[node_id] as Dictionary).get("reward_preview", ""))


static func _quota_types(def: RegionDef, rng: RandomNumberGenerator) -> Array[String]:
	var middle: Array[String] = []
	# 入口固定 combat；终点固定 boss；中间填配额剩余
	var combat_left: int = maxi(0, def.combat - 1)
	var elite_left: int = def.elite
	var treasure_left: int = def.treasure
	var shop_left: int = def.shop
	var event_left: int = def.event
	var fountain_left: int = def.fountain
	for _i in combat_left:
		middle.append("combat")
	for _i in elite_left:
		middle.append("elite")
	for _i in treasure_left:
		middle.append("treasure")
	for _i in shop_left:
		middle.append("shop")
	for _i in event_left:
		middle.append("event")
	for _i in fountain_left:
		middle.append("fountain")
	# 若总数不够 node_count-2，用 combat 补；过多则截断
	var need: int = def.node_count - 2
	while middle.size() < need:
		middle.append("combat")
	while middle.size() > need:
		middle.pop_back()
	_shuffle(middle, rng)
	var out: Array[String] = ["combat"]
	out.append_array(middle)
	out.append("boss")
	return out


static func _preview_for(t: String) -> String:
	match t:
		"combat":
			return "祝福"
		"elite":
			return "精英"
		"treasure":
			return "遗物"
		"shop":
			return "商店"
		"event", "fountain":
			return "事件"
		"boss":
			return "Boss"
		_:
			return t


static func _build_edges(ids: Array[String], types: Array[String], rng: RandomNumberGenerator) -> Array:
	## 按拓扑序连边：先铺一条脊骨 n0→n1→…→boss，再为战斗/精英加 1~2 条旁支。
	var edges: Array = []
	var n: int = ids.size()
	var boss_i: int = n - 1
	## 脊骨：保证最长路径覆盖全部节点（满足「至少 8 房」可走通）。
	for i in range(0, boss_i):
		if types[i] == "elite" and types[i + 1] == "elite":
			## 精英不相邻：跳到下一非精英或 boss
			var j := i + 2
			while j < boss_i and types[j] == "elite":
				j += 1
			j = mini(j, boss_i)
			edges.append({"from": ids[i], "to": ids[j]})
		else:
			edges.append({"from": ids[i], "to": ids[i + 1]})
	for i in range(0, boss_i):
		var from_id: String = ids[i]
		var from_t: String = types[i]
		if from_t in ["treasure", "shop", "event", "fountain"]:
			## 内容房偶发额外边
			if rng.randi_range(0, 1) == 0:
				continue
		var candidates: Array[int] = []
		for j in range(i + 2, n):
			if from_t == "elite" and types[j] == "elite":
				continue
			## 避免重复脊骨边
			if j == i + 1:
				continue
			candidates.append(j)
		if candidates.is_empty():
			continue
		var extra: int = 1
		if from_t == "combat" or from_t == "elite":
			extra = rng.randi_range(1, mini(2, candidates.size()))
		else:
			extra = 1
		extra = clampi(extra, 1, candidates.size())
		_shuffle_int(candidates, rng)
		for k in extra:
			edges.append({"from": from_id, "to": ids[candidates[k]]})
	return edges


static func _ensure_shop_before_boss(ids: Array[String], types: Array[String], edges: Array, rng: RandomNumberGenerator) -> void:
	var shop_idx := -1
	for i in types.size():
		if types[i] == "shop":
			shop_idx = i
			break
	if shop_idx < 0:
		return
	var boss_id: String = ids[ids.size() - 1]
	var shop_id: String = ids[shop_idx]
	# 确保 shop -> boss 边存在
	var has := false
	for e in edges:
		if str(e.get("from", "")) == shop_id and str(e.get("to", "")) == boss_id:
			has = true
			break
	if not has:
		edges.append({"from": shop_id, "to": boss_id})
	# 避免 shop 只有远离 boss 的边：再确保至少一个前驱指向 shop（非入口可选）
	var has_in := false
	for e in edges:
		if str(e.get("to", "")) == shop_id:
			has_in = true
			break
	if not has_in and shop_idx > 0:
		var from_i: int = rng.randi_range(0, shop_idx - 1)
		edges.append({"from": ids[from_i], "to": shop_id})


static func _ensure_connectivity(ids: Array[String], types: Array[String], edges: Array, _rng: RandomNumberGenerator) -> void:
	var outs: Dictionary = {}
	for id in ids:
		outs[id] = []
	for e in edges:
		(outs[str(e["from"])] as Array).append(str(e["to"]))
	var entrance: String = ids[0]
	var boss: String = ids[ids.size() - 1]
	# 每个节点从入口可达
	var reach: Dictionary = {}
	_dfs_mark(outs, entrance, reach)
	for i in range(1, ids.size()):
		var id: String = ids[i]
		if reach.has(id):
			continue
		# 从最近可达前驱连过来
		var linked := false
		for j in range(i - 1, -1, -1):
			if reach.has(ids[j]):
				if types[j] == "elite" and types[i] == "elite":
					continue
				edges.append({"from": ids[j], "to": id})
				(outs[ids[j]] as Array).append(id)
				linked = true
				break
		if not linked:
			edges.append({"from": entrance, "to": id})
			(outs[entrance] as Array).append(id)
		reach.clear()
		_dfs_mark(outs, entrance, reach)
	# 每个非 boss 能走到 boss：若不能，加边到 boss（尊重精英不相邻）
	for i in range(0, ids.size() - 1):
		var id: String = ids[i]
		if _can_reach(outs, id, boss):
			continue
		if types[i] == "elite" and types[ids.size() - 1] == "elite":
			pass
		edges.append({"from": id, "to": boss})
		(outs[id] as Array).append(boss)


static func _can_reach(outs: Dictionary, from_id: String, to_id: String) -> bool:
	if from_id == to_id:
		return true
	var seen: Dictionary = {}
	var stack: Array = [from_id]
	while not stack.is_empty():
		var cur: String = str(stack.pop_back())
		if seen.has(cur):
			continue
		seen[cur] = true
		for nxt in outs.get(cur, []):
			if str(nxt) == to_id:
				return true
			stack.append(str(nxt))
	return false


static func _dfs_mark(outs: Dictionary, start: String, reach: Dictionary) -> void:
	var stack: Array = [start]
	while not stack.is_empty():
		var cur: String = str(stack.pop_back())
		if reach.has(cur):
			continue
		reach[cur] = true
		for nxt in outs.get(cur, []):
			stack.append(str(nxt))


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _shuffle_int(arr: Array[int], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
