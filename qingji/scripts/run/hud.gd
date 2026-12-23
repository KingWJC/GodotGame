class_name HudView
extends Control

## 局内 HUD。数字每帧从 Run 和玩家读，不另存一份。节点名/文本契约保持。

var _display_hp: float = -1.0
var _chip_hp: float = -1.0
var _minimap_room_id: int = -1
var _minimap_used: Rect2i = Rect2i()
var _minimap_cell: float = 1.0
var _minimap_origin: Vector2 = Vector2.ZERO
var _minimap_expanded: bool = false
var _title_room_id: int = -1
var _title_ttl: float = 0.0


func _ready() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	Layout.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)
	_ensure_labels()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			_minimap_expanded = not _minimap_expanded
			_minimap_room_id = -1 ## 强制重建尺寸
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	refresh()
	_tick_hp_chip(delta)
	_tick_room_title(delta)
	_refresh_offscreen_hints()


func refresh() -> void:
	_ensure_labels()
	var body := Run.bound_player()
	var hp := 0.0
	var max_hp := 250.0
	if body != null:
		hp = body.hp
		max_hp = body.max_hp
	if _display_hp < 0.0:
		_display_hp = hp
		_chip_hp = hp
	$HpLabel.text = "%d/%d" % [int(round(hp)), int(round(max_hp))]
	var hp_bar := $HpBar as ProgressBar
	hp_bar.max_value = maxf(max_hp, 1.0)
	hp_bar.value = clampf(hp, 0.0, max_hp)
	var chip := get_node_or_null("HpChipBar") as ProgressBar
	if chip != null:
		chip.max_value = maxf(max_hp, 1.0)
		chip.value = clampf(_chip_hp, 0.0, max_hp)
	$ResolveLabel.text = "%d/100" % Run.resolve
	var resolve_bar := $ResolveBar as ProgressBar
	resolve_bar.max_value = 100.0
	resolve_bar.value = Run.resolve
	if Run.resolve >= 100:
		resolve_bar.modulate = Color(1.25, 1.05, 0.55, 1.0)
	elif Run.rage_pulse_frames > 0:
		resolve_bar.modulate = Color(1.2, 0.7, 0.5, 1.0)
	else:
		resolve_bar.modulate = Color.WHITE
	$SigilLabel.text = str(Run.sigils)
	$Skill0Label.text = "%.1f" % Run.skill_cooldown_seconds(0)
	$Skill1Label.text = "%.1f" % Run.skill_cooldown_seconds(1)
	_refresh_skill_feedback(0, "Skill0Icon", "Skill0Sweep")
	_refresh_skill_feedback(1, "Skill1Icon", "Skill1Sweep")
	_refresh_dash_charges(body)
	if Run.greed_flash_frames > 0:
		$SigilLabel.modulate = Color(1.2, 1.05, 0.4, 1.0)
	else:
		$SigilLabel.modulate = Color.WHITE
	$MapLabel.text = _map_label_text()
	_refresh_route_nodes()
	_refresh_room_minimap()
	_refresh_room_hint()
	var boss := get_tree().get_first_node_in_group("boss")
	var show_boss := is_instance_valid(boss) and boss is EnemyController and (boss as EnemyController).hp > 0.0
	$BossBar.visible = show_boss
	$BossLabel.visible = show_boss
	var phase_mark := get_node_or_null("BossPhaseMark") as ColorRect
	if phase_mark != null:
		phase_mark.visible = show_boss
	var boss_frame := get_node_or_null("BossFrame") as CanvasItem
	if boss_frame != null:
		boss_frame.visible = show_boss
	if show_boss:
		var boss_body := boss as EnemyController
		var boss_bar := $BossBar as ProgressBar
		boss_bar.max_value = boss_body.definition.max_hp
		boss_bar.value = boss_body.hp
		$BossLabel.text = boss_body.definition.display_name
		if phase_mark != null:
			## 半血阶段刻度（相对 BossBar 中点）。
			var bb := $BossBar as ProgressBar
			phase_mark.position = Vector2(bb.position.x + bb.size.x * 0.5 - 1.0, bb.position.y)
			phase_mark.size = Vector2(2, bb.size.y)
	_refresh_relics()
	_refresh_boons()


func _tick_hp_chip(delta: float) -> void:
	var body := Run.bound_player()
	if body == null:
		return
	if body.hp < _chip_hp:
		_chip_hp = move_toward(_chip_hp, body.hp, maxf(12.0, (_chip_hp - body.hp) * 2.0) * delta)
	else:
		_chip_hp = body.hp


func _ensure_labels() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	if has_node("HpLabel"):
		if get_node_or_null("HpChipBar") == null:
			_add_bar("HpChipBar", Vector2(14, 14), Vector2(148, 12), Color(0.55, 0.22, 0.24, 0.85))
			move_child($HpChipBar, $HpBar.get_index())
		if get_node_or_null("BossPhaseMark") == null:
			var mark := ColorRect.new()
			mark.name = "BossPhaseMark"
			mark.size = Vector2(2, 14)
			mark.color = Color(1.0, 0.95, 0.8, 0.9)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.visible = false
			add_child(mark)
		if get_node_or_null("RoomHint") == null:
			_add_label("RoomHint", Vector2(420, 8), 10)
		if get_node_or_null("KeyHint") == null:
			_add_key_hint()
		else:
			_place_key_hint(get_node("KeyHint") as Label)
		if get_node_or_null("RoomTitle") == null:
			_ensure_room_title()
		if get_node_or_null("OffscreenHints") == null:
			var off := Control.new()
			off.name = "OffscreenHints"
			off.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Layout.fill_parent(off)
			add_child(off)
		_apply_commercial_hud_layout()
		return
	## 商业布局初始落点（随后 _apply_commercial_hud_layout 统一精修）
	_add_panel("HudPanel", Vector2(8, 6), Vector2(188, 54))
	_add_bar("HpChipBar", Vector2(16, 18), Vector2(128, 11), Color(0.55, 0.22, 0.24, 0.85))
	_add_bar("HpBar", Vector2(16, 18), Vector2(128, 11), Color(0.86, 0.28, 0.32, 1.0))
	_add_label("HpLabel", Vector2(148, 16), 11)
	_add_bar("ResolveBar", Vector2(16, 38), Vector2(128, 8), Color(0.38, 0.58, 0.98, 1.0))
	_add_label("ResolveLabel", Vector2(148, 35), 10)
	_add_icon("SigilIcon", "res://assets/art/ui/icon_sigil.png", Vector2(568, 8))
	_add_label("SigilLabel", Vector2(590, 8), 12)
	_add_label("MapLabel", Vector2(420, 8), 11)
	_add_label("RouteNodes", Vector2(420, 22), 10)
	_add_label("RoomHint", Vector2(220, 44), 11)
	_add_panel("SkillPanel", Vector2(8, 298), Vector2(156, 50))
	_add_icon("Skill0Icon", "res://assets/art/ui/icon_skill.png", Vector2(18, 308))
	_add_label("Skill0Label", Vector2(50, 318), 11)
	_add_icon("Skill1Icon", "res://assets/art/ui/icon_skill.png", Vector2(86, 308))
	_add_label("Skill1Label", Vector2(118, 318), 11)
	_add_bar("BossBar", Vector2(210, 6), Vector2(220, 11), Color(0.78, 0.22, 0.48, 1.0))
	_add_label("BossLabel", Vector2(210, 20), 11)
	var mark2 := ColorRect.new()
	mark2.name = "BossPhaseMark"
	mark2.size = Vector2(2, 11)
	mark2.color = Color(1.0, 0.95, 0.8, 0.9)
	mark2.visible = false
	add_child(mark2)
	var relics := HBoxContainer.new()
	relics.name = "RelicRow"
	relics.position = Vector2(8, 64)
	relics.custom_minimum_size = Vector2(200, 22)
	relics.add_theme_constant_override("separation", 3)
	add_child(relics)
	var boons := HBoxContainer.new()
	boons.name = "BoonRow"
	boons.position = Vector2(8, 88)
	boons.custom_minimum_size = Vector2(200, 22)
	boons.add_theme_constant_override("separation", 3)
	add_child(boons)
	_add_key_hint()
	_ensure_room_title()
	var off2 := Control.new()
	off2.name = "OffscreenHints"
	off2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Layout.fill_parent(off2)
	add_child(off2)
	_apply_commercial_hud_layout()


func _add_key_hint() -> void:
	var kh := Label.new()
	kh.name = "KeyHint"
	kh.add_theme_font_size_override("font_size", 10)
	kh.modulate = Color(0.65, 0.7, 0.8, 0.85)
	kh.text = "Esc 暂停 · Tab 小地图"
	kh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kh.clip_text = true
	_place_key_hint(kh)
	add_child(kh)


func _place_key_hint(kh: Label) -> void:
	if kh == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	kh.position = Vector2((Layout.VIEW_W - 280.0) * 0.5, Layout.VIEW_H - 22.0)
	kh.size = Vector2(280, 18)
	kh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kh.add_theme_font_size_override("font_size", 10)
	kh.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74, 0.8))


func _ensure_room_title() -> void:
	if get_node_or_null("RoomTitle") != null:
		return
	var title := Label.new()
	title.name = "RoomTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	title.position = Vector2((Layout.VIEW_W - 420.0) * 0.5, 78)
	title.size = Vector2(420, 32)
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = Color(1, 1, 1, 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)


func _tick_room_title(delta: float) -> void:
	var title := get_node_or_null("RoomTitle") as Label
	if title == null:
		return
	var host := get_tree().get_first_node_in_group("room_host")
	if host == null or host.get_child_count() == 0:
		return
	var room := host.get_child(0)
	var rid := room.get_instance_id()
	if rid != _title_room_id:
		_title_room_id = rid
		_title_ttl = 1.5
		var def_id := ""
		if room.get("room_def") is RoomDef:
			def_id = (room.room_def as RoomDef).id
		var type_name := str(Run.current_room.get("type", ""))
		title.text = "%s · %s" % [_type_cn(type_name), def_id]
		title.modulate = Color(1, 1, 1, 1)
	if _title_ttl > 0.0:
		_title_ttl = maxf(0.0, _title_ttl - delta)
		var a := clampf(_title_ttl / 0.4, 0.0, 1.0) if _title_ttl < 0.4 else 1.0
		title.modulate.a = a


func _refresh_room_hint() -> void:
	var hint := get_node_or_null("RoomHint") as Label
	if hint == null:
		return
	var room_type := str(Run.current_room.get("type", ""))
	var text := _type_cn(room_type)
	var host := get_tree().get_first_node_in_group("room_host")
	if host != null and host.get_child_count() > 0:
		var waves := host.get_child(0).get_node_or_null("WaveController")
		if waves != null and waves.get("wave_count") != null:
			var wi := int(waves.wave_index) + 1
			var wt := int(waves.wave_count)
			if wt > 0:
				text += " · 波次 %d/%d" % [clampi(wi, 1, wt), wt]
	hint.text = text


func _type_cn(type_name: String) -> String:
	match type_name:
		"combat":
			return "战斗"
		"elite":
			return "精英"
		"treasure":
			return "宝箱"
		"shop":
			return "商店"
		"event":
			return "事件"
		"boss":
			return "Boss"
		_:
			return ""


func _refresh_skill_feedback(slot: int, icon_name: String, sweep_name: String) -> void:
	var icon := get_node_or_null(icon_name) as Control
	if icon == null:
		return
	var cd := Run.skill_cooldown_seconds(slot)
	var skill: SkillDef = null
	if slot >= 0 and slot < Run.skill_slots.size():
		skill = Run.skill_slots[slot]
	## 按技能贴设定 FX 图标 + 氏族色微染
	if icon is TextureRect and skill != null:
		var Palette = preload("res://scripts/art/setting_palette.gd")
		var tex_path := Palette.skill_icon_path(str(skill.id))
		if skill.icon != null:
			(icon as TextureRect).texture = skill.icon
		elif ResourceLoader.exists(tex_path):
			(icon as TextureRect).texture = load(tex_path) as Texture2D
		var clan_col: Color = Palette.color_of_clan(Palette.clan_of_skill(str(skill.id)))
		icon.set_meta("clan_tint", clan_col)
	var ready := cd <= 0.001
	var base_tint: Color = icon.get_meta("clan_tint", Color.WHITE) if icon.has_meta("clan_tint") else Color.WHITE
	icon.modulate = base_tint if ready else Color(0.45, 0.5, 0.55, 0.9)
	var icon_sz := icon.size.x if icon.size.x > 1.0 else 28.0
	var sweep := get_node_or_null(sweep_name) as ColorRect
	if sweep == null:
		sweep = ColorRect.new()
		sweep.name = sweep_name
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sweep.color = Color(0.05, 0.05, 0.08, 0.55)
		add_child(sweep)
	sweep.position = icon.position
	sweep.size = Vector2(icon_sz, icon_sz)
	if ready or skill == null or skill.cooldown_seconds <= 0.0:
		sweep.visible = false
	else:
		var ratio := clampf(cd / skill.cooldown_seconds, 0.0, 1.0)
		sweep.visible = true
		sweep.size = Vector2(icon_sz, icon_sz * ratio)
		sweep.position = icon.position + Vector2(0, icon_sz * (1.0 - ratio))
	var key := get_node_or_null("Skill%dKey" % slot) as Label
	if key == null:
		key = Label.new()
		key.name = "Skill%dKey" % slot
		key.add_theme_font_size_override("font_size", 9)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(key)
	key.text = "Q" if slot == 0 else "E"
	key.position = icon.position + Vector2(icon_sz - 10.0, -2.0)
	key.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55, 1.0))


func _map_label_text() -> String:
	## 区-房短码；保留 MapLabel 节点名契约。
	var region := int(Run.region_index)
	var node_id := str(Run.room_node_id)
	if node_id.is_empty():
		return "B%d · 房%d" % [region, int(Run.floor)]
	return "B%d · %s" % [region, node_id]


func _refresh_route_nodes() -> void:
	var label := get_node_or_null("RouteNodes") as Label
	if label == null:
		return
	var parts: PackedStringArray = []
	var taken: Array = Run.route_taken
	var max_show := mini(taken.size(), 12)
	for index in max_show:
		parts.append(_route_short(str(taken[index])))
	if parts.is_empty():
		parts.append("-")
	## 出度预告（未走完时）
	if Run.has_method("current_door_options") and bool(Run.get("_cleared")):
		var doors: Array = Run.current_door_options()
		if not doors.is_empty():
			var previews: PackedStringArray = []
			for d in doors:
				previews.append(str((d as Dictionary).get("reward_preview", "?")))
			parts.append(">%s" % "/".join(previews))
	label.text = " ".join(parts)


## 右上房间小地图：简洁线框——整块地板 + 仅墙/门，默认不堆敌人点。
func _refresh_room_minimap() -> void:
	var map := get_node_or_null("RoomMiniMap") as Control
	if map == null:
		map = Control.new()
		map.name = "RoomMiniMap"
		map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.clip_contents = true
		add_child(map)
		var border := ColorRect.new()
		border.name = "Border"
		border.color = Color(0.78, 0.62, 0.32, 0.9)
		border.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(border)
		var bg := ColorRect.new()
		bg.name = "Bg"
		bg.color = Color(0.08, 0.07, 0.1, 0.92)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map.add_child(bg)
		var layer := Node2D.new()
		layer.name = "Cells"
		map.add_child(layer)
		var pip := Polygon2D.new()
		pip.name = "PlayerPip"
		pip.color = Color(1.0, 0.9, 0.35, 1.0)
		pip.z_index = 2
		map.add_child(pip)
	var cells := map.get_node_or_null("Cells") as Node2D
	var pip_n := map.get_node_or_null("PlayerPip") as Polygon2D
	if cells == null:
		return
	var host := get_tree().get_first_node_in_group("room_host")
	if host == null or host.get_child_count() == 0:
		if pip_n:
			pip_n.visible = false
		return
	var room := host.get_child(0) as Node2D
	var walls := room.get_node_or_null("Walls") as TileMapLayer
	if walls == null:
		if pip_n:
			pip_n.visible = false
		return
	var used := walls.get_used_rect()
	var want_size := _minimap_fit_size(used, _minimap_expanded)
	## 商业布局：右上角，避开徽记行（y≈26 起）与 Boss 区
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var want_pos := Vector2(Layout.VIEW_W - want_size.x - 12.0, 36.0)
	if map.size != want_size or map.position != want_pos:
		map.position = want_pos
		map.custom_minimum_size = want_size
		map.size = want_size
		var border2 := map.get_node_or_null("Border") as ColorRect
		if border2:
			border2.position = Vector2.ZERO
			border2.size = want_size
			border2.color = Color(0.82, 0.66, 0.34, 0.95)
		var bg2 := map.get_node_or_null("Bg") as ColorRect
		if bg2:
			bg2.position = Vector2(2, 2)
			bg2.size = want_size - Vector2(4, 4)
			bg2.color = Color(0.06, 0.05, 0.08, 0.94)
		_ensure_minimap_caption(map)
		_minimap_room_id = -1
	var room_id := room.get_instance_id()
	## 展开切换也要重建（敌人点显隐）
	var expand_tag := 1 if _minimap_expanded else 0
	if room_id != _minimap_room_id or int(map.get_meta("expand_tag", -1)) != expand_tag:
		if _minimap_expanded and not Run.region_graph.is_empty():
			_rebuild_region_graph_map(map, cells)
			if pip_n:
				pip_n.visible = false
		else:
			_rebuild_minimap_cells(map, cells, walls, room)
		_minimap_room_id = room_id
		map.set_meta("expand_tag", expand_tag)
	if _minimap_expanded and not Run.region_graph.is_empty():
		## 区域图模式：玩家点隐藏，当前节点已在图上高亮。
		if pip_n:
			pip_n.visible = false
		return
	var player := get_tree().get_first_node_in_group("run_player") as Node2D
	if pip_n == null:
		return
	if player == null or not is_instance_valid(player) or _minimap_used.size.x <= 0:
		pip_n.visible = false
		return
	pip_n.visible = true
	var local := walls.to_local(player.global_position)
	var tx := local.x / 32.0 - float(_minimap_used.position.x)
	var ty := local.y / 32.0 - float(_minimap_used.position.y)
	var half := maxf(_minimap_cell * 0.55, 2.5)
	## 菱形玩家点
	pip_n.polygon = PackedVector2Array([
		Vector2(0, -half), Vector2(half, 0), Vector2(0, half), Vector2(-half, 0),
	])
	pip_n.position = _minimap_origin + Vector2(tx * _minimap_cell, ty * _minimap_cell)


func _ensure_minimap_caption(map: Control) -> void:
	var cap := map.get_node_or_null("Caption") as Label
	if cap == null:
		cap = Label.new()
		cap.name = "Caption"
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_theme_font_size_override("font_size", 9)
		cap.add_theme_color_override("font_color", Color(0.92, 0.8, 0.5, 0.95))
		map.add_child(cap)
	cap.text = "区域图 Tab" if _minimap_expanded else "地图 Tab"
	cap.position = Vector2(4, 2)
	cap.size = Vector2(map.size.x - 8.0, 12)


func _minimap_fit_size(used: Rect2i, expanded: bool) -> Vector2:
	## 默认紧凑精致；Tab 展开放大。
	var max_box := Vector2(260, 200) if expanded else Vector2(120, 92)
	var min_box := Vector2(100, 80) if expanded else Vector2(84, 64)
	if used.size.x <= 0 or used.size.y <= 0:
		return Vector2(120, 90) if not expanded else Vector2(220, 160)
	var aspect := float(used.size.x) / float(used.size.y)
	var w: float
	var h: float
	if aspect >= 1.0:
		w = max_box.x
		h = clampf(w / aspect, min_box.y, max_box.y)
	else:
		h = max_box.y
		w = clampf(h * aspect, min_box.x, max_box.x)
	return Vector2(roundf(w), roundf(h))


func _rebuild_region_graph_map(map: Control, cells: Node2D) -> void:
	## Tab 展开：画当前区域节点图（类型色 + 当前高亮 + 已访问）。
	for child in cells.get_children():
		child.queue_free()
	var graph: Dictionary = Run.region_graph
	var nodes: Dictionary = graph.get("nodes", {})
	if nodes.is_empty():
		return
	var ids: Array = nodes.keys()
	ids.sort()
	var cols := 5
	var pad := Vector2(14, 22)
	var cell := Vector2(44, 28)
	var i := 0
	var pos_of: Dictionary = {}
	for nid in ids:
		var col := i % cols
		var row := int(i / cols)
		var p := pad + Vector2(float(col) * cell.x, float(row) * cell.y)
		pos_of[nid] = p + Vector2(10, 10)
		i += 1
	## 边
	var edges: Array = graph.get("edges", [])
	for e in edges:
		var a := str((e as Dictionary).get("from", (e as Dictionary).get("a", "")))
		var b := str((e as Dictionary).get("to", (e as Dictionary).get("b", "")))
		if not pos_of.has(a) or not pos_of.has(b):
			## 出度可能存在节点字典 edges: {from: [to,...]}
			continue
		var line := Line2D.new()
		line.width = 1.2
		line.default_color = Color(0.55, 0.5, 0.4, 0.7)
		line.add_point(pos_of[a])
		line.add_point(pos_of[b])
		cells.add_child(line)
	## 也支持 adjacency 字典
	var adj: Dictionary = graph.get("adjacency", graph.get("out", {}))
	if adj is Dictionary:
		for from_id in adj.keys():
			var tos = adj[from_id]
			if typeof(tos) != TYPE_ARRAY:
				continue
			for to_id in tos:
				var a2 := str(from_id)
				var b2 := str(to_id)
				if typeof(to_id) == TYPE_DICTIONARY:
					b2 = str((to_id as Dictionary).get("to", (to_id as Dictionary).get("node_id", "")))
				if not pos_of.has(a2) or not pos_of.has(b2):
					continue
				var line2 := Line2D.new()
				line2.width = 1.2
				line2.default_color = Color(0.55, 0.5, 0.4, 0.7)
				line2.add_point(pos_of[a2])
				line2.add_point(pos_of[b2])
				cells.add_child(line2)
	for nid in ids:
		var node: Dictionary = nodes[nid]
		var t := str(node.get("type", "combat"))
		var color := Color(0.55, 0.55, 0.6, 1.0)
		match t:
			"combat":
				color = Color(0.45, 0.7, 0.45, 1.0)
			"elite":
				color = Color(0.9, 0.45, 0.35, 1.0)
			"shop":
				color = Color(0.95, 0.8, 0.35, 1.0)
			"treasure":
				color = Color(0.85, 0.7, 0.95, 1.0)
			"event", "fountain":
				color = Color(0.45, 0.75, 0.95, 1.0)
			"boss":
				color = Color(0.95, 0.35, 0.4, 1.0)
		var at: Vector2 = pos_of[nid]
		var r := 7.0
		if str(nid) == str(Run.room_node_id):
			r = 9.0
			color = color.lightened(0.25)
			var ring := Polygon2D.new()
			ring.polygon = PackedVector2Array([
				at + Vector2(0, -r - 3), at + Vector2(r + 3, 0), at + Vector2(0, r + 3), at + Vector2(-r - 3, 0),
			])
			ring.color = Color(1.0, 0.88, 0.4, 0.85)
			cells.add_child(ring)
		var pip := Polygon2D.new()
		pip.polygon = PackedVector2Array([
			at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0),
		])
		pip.color = color
		cells.add_child(pip)


func _rebuild_minimap_cells(map: Control, cells: Node2D, walls: TileMapLayer, room: Node2D) -> void:
	for child in cells.get_children():
		child.queue_free()
	var used := walls.get_used_rect()
	_minimap_used = used
	if used.size.x <= 0 or used.size.y <= 0:
		return
	var pad := 5.0
	var avail := map.size - Vector2(pad * 2.0, pad * 2.0)
	_minimap_cell = minf(avail.x / float(used.size.x), avail.y / float(used.size.y))
	_minimap_cell = maxf(_minimap_cell, 2.0)
	_minimap_origin = Vector2(pad, pad) + (
		avail - Vector2(_minimap_cell * float(used.size.x), _minimap_cell * float(used.size.y))
	) * 0.5
	## 整块地板一次铺满（简洁）
	var floor_poly := Polygon2D.new()
	var fw := _minimap_cell * float(used.size.x)
	var fh := _minimap_cell * float(used.size.y)
	var o := _minimap_origin
	floor_poly.polygon = PackedVector2Array([
		o, o + Vector2(fw, 0), o + Vector2(fw, fh), o + Vector2(0, fh),
	])
	floor_poly.color = Color(0.14, 0.12, 0.11, 1.0)
	cells.add_child(floor_poly)
	var cell_draw := maxf(_minimap_cell - 0.4, 1.5)
	## 只画墙与门，不画空地格
	for y in used.size.y:
		for x in used.size.x:
			var tile := Vector2i(used.position.x + x, used.position.y + y)
			if walls.get_cell_source_id(tile) == -1:
				continue
			var atlas := walls.get_cell_atlas_coords(tile)
			var is_door := atlas == Vector2i(0, 2)
			var poly := Polygon2D.new()
			var p := _minimap_origin + Vector2(float(x) * _minimap_cell, float(y) * _minimap_cell)
			poly.polygon = PackedVector2Array([
				p, p + Vector2(cell_draw, 0), p + Vector2(cell_draw, cell_draw), p + Vector2(0, cell_draw),
			])
			poly.color = Color(0.95, 0.78, 0.32, 1.0) if is_door else Color(0.55, 0.58, 0.68, 1.0)
			cells.add_child(poly)
	## 门锚点小金点；敌人仅展开时显示
	_add_minimap_pips(cells, room.get_meta("anchor_doors", []) as Array, Color(1.0, 0.82, 0.35, 1.0), 0.35)
	if _minimap_expanded:
		_add_minimap_pips(cells, room.get_meta("anchor_enemies", []) as Array, Color(0.95, 0.4, 0.4, 0.95), 0.28)


func _add_minimap_pips(cells: Node2D, anchors: Array, color: Color, scale: float = 0.4) -> void:
	var r := maxf(_minimap_cell * scale, 1.8)
	for at in anchors:
		var pos: Vector2 = at
		var tx := pos.x / 32.0 - float(_minimap_used.position.x)
		var ty := pos.y / 32.0 - float(_minimap_used.position.y)
		var pip := Polygon2D.new()
		var c := _minimap_origin + Vector2(tx * _minimap_cell, ty * _minimap_cell)
		pip.polygon = PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
		])
		pip.color = color
		pip.z_index = 1
		cells.add_child(pip)


func _refresh_offscreen_hints() -> void:
	var host_ui := get_node_or_null("OffscreenHints") as Control
	if host_ui == null:
		return
	for c in host_ui.get_children():
		c.queue_free()
	var room_host := get_tree().get_first_node_in_group("room_host")
	if room_host == null or room_host.get_child_count() == 0:
		return
	var room := room_host.get_child(0) as Node2D
	var cam := room.get_node_or_null("Camera2D") as Camera2D
	var player := get_tree().get_first_node_in_group("run_player") as Node2D
	if cam == null or player == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var view_size := Vector2(Layout.VIEW_W, Layout.VIEW_H)
	var view := Rect2(cam.get_screen_center_position() - view_size * 0.5, view_size)
	var targets: Array = []
	for d in room.get_meta("anchor_doors", []) as Array:
		targets.append({"pos": d, "color": Color(1.0, 0.85, 0.3, 0.95)})
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node2D and is_instance_valid(e):
			targets.append({"pos": (e as Node2D).global_position, "color": Color(0.95, 0.35, 0.35, 0.9)})
	for t in targets:
		var gp: Vector2 = t["pos"]
		if view.has_point(gp):
			continue
		var dir := (gp - player.global_position).normalized()
		var edge := Vector2(320, 180) + dir * 150.0
		edge.x = clampf(edge.x, 16.0, 624.0)
		edge.y = clampf(edge.y, 16.0, 344.0)
		var pip := ColorRect.new()
		pip.size = Vector2(8, 8)
		pip.position = edge - pip.size * 0.5
		pip.color = t["color"]
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host_ui.add_child(pip)


func _route_short(type_name: String) -> String:
	match type_name:
		"combat":
			return "C"
		"elite":
			return "E"
		"treasure":
			return "T"
		"shop":
			return "S"
		"event":
			return "F"
		"boss":
			return "B"
		_:
			return "?"


func _refresh_dash_charges(body: PlayerController) -> void:
	var label := get_node_or_null("DashChargesLabel") as Label
	if label == null:
		label = Label.new()
		label.name = "DashChargesLabel"
		label.position = Vector2(170, 318)
		label.add_theme_font_size_override("font_size", 11)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	if body == null:
		label.text = ""
		return
	label.text = "翻滚 %d/%d" % [body.charges, body.max_dash_charges()]


func _refresh_relics() -> void:
	var row := get_node_or_null("RelicRow") as HBoxContainer
	if row == null:
		return
	var ids: Array = Run.held_relic_ids()
	while row.get_child_count() > ids.size():
		row.get_child(row.get_child_count() - 1).queue_free()
	while row.get_child_count() < ids.size():
		var wrap := Control.new()
		wrap.custom_minimum_size = Vector2(22, 22)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(20, 20)
		icon.size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wrap.add_child(icon)
		var stack := Label.new()
		stack.name = "Stack"
		stack.position = Vector2(12, 10)
		stack.add_theme_font_size_override("font_size", 9)
		stack.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55, 1.0))
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(stack)
		row.add_child(wrap)
	for index in ids.size():
		var wrap2 := row.get_child(index) as Control
		if wrap2 == null:
			continue
		var relic_id := str(ids[index])
		var stacks := Run.relic_stacks(relic_id)
		var def := load("res://data/relics/%s.tres" % relic_id) as RelicDef
		var icon2 := wrap2.get_node_or_null("Icon") as TextureRect
		if icon2 != null:
			if def != null and def.icon != null:
				icon2.texture = def.icon
			else:
				icon2.texture = load("res://assets/art/ui/icon_relic.png") as Texture2D
			var tip := relic_id
			if def != null:
				tip = "%s×%d\n%s" % [def.display_name, stacks, def.short_effect]
			icon2.tooltip_text = tip
		var stack2 := wrap2.get_node_or_null("Stack") as Label
		if stack2 != null:
			stack2.text = str(stacks) if stacks > 1 else ""
		## 短脉冲：层数变化时闪一下
		if wrap2.get_meta("pulse_stacks", -1) != stacks:
			wrap2.set_meta("pulse_stacks", stacks)
			_pulse_icon(wrap2)


func _pulse_icon(wrap: Control) -> void:
	if wrap == null:
		return
	wrap.scale = Vector2(1.35, 1.35)
	var tw := wrap.create_tween()
	tw.tween_property(wrap, "scale", Vector2.ONE, 0.18)


func _refresh_boons() -> void:
	var row := get_node_or_null("BoonRow") as HBoxContainer
	if row == null:
		return
	var boons: Array = Run.held_boons() if Run.has_method("held_boons") else []
	while row.get_child_count() > boons.size():
		row.get_child(row.get_child_count() - 1).queue_free()
	while row.get_child_count() < boons.size():
		var wrap := Control.new()
		wrap.custom_minimum_size = Vector2(22, 22)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(20, 20)
		icon.size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wrap.add_child(icon)
		var lv := Label.new()
		lv.name = "Level"
		lv.position = Vector2(12, 10)
		lv.add_theme_font_size_override("font_size", 9)
		lv.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 1.0))
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(lv)
		row.add_child(wrap)
	for index in boons.size():
		var wrap2 := row.get_child(index) as Control
		if wrap2 == null:
			continue
		var b: Dictionary = boons[index]
		var bid := str(b.get("id", ""))
		var pid := str(b.get("patron_id", ""))
		var icon2 := wrap2.get_node_or_null("Icon") as TextureRect
		if icon2 != null:
			var tex: Texture2D = null
			if pid != "" and bid != "":
				var def := load("res://data/boons/%s/%s.tres" % [pid, bid]) as BoonDef
				if def != null:
					tex = def.icon
			if tex == null:
				tex = load("res://assets/art/fx/skill_plant.png") as Texture2D
			icon2.texture = tex
			icon2.tooltip_text = "%s Lv%d [%s]\n%s" % [
				str(b.get("display_name", bid)),
				int(b.get("level", 1)),
				str(b.get("slot", "")),
				str(b.get("short_effect", "")),
			]
		if wrap2.get_meta("pulse_lv", -1) != int(b.get("level", 1)) or wrap2.get_meta("pulse_id", "") != bid:
			wrap2.set_meta("pulse_lv", int(b.get("level", 1)))
			wrap2.set_meta("pulse_id", bid)
			_pulse_icon(wrap2)
		var lv2 := wrap2.get_node_or_null("Level") as Label
		if lv2 != null:
			lv2.text = str(int(b.get("level", 1)))


func _add_panel(node_name: String, at: Vector2, size: Vector2) -> void:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = at
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)


func _add_label(node_name: String, at: Vector2, font_size: int) -> void:
	var label := Label.new()
	label.name = node_name
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)


func _add_bar(node_name: String, at: Vector2, size: Vector2, fill: Color) -> void:
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var bar := ProgressBar.new()
	bar.name = node_name
	bar.position = at
	bar.custom_minimum_size = size
	bar.size = size
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiTheme.bar_track())
	bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(fill))
	add_child(bar)


func _apply_commercial_hud_layout() -> void:
	## 分区相对 960×540：TL 生命板 · 其下遗物/祝福 · TC Boss · TR 徽记+小地图 · BL 技能坞 · BC 操作提示
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var vw: float = float(Layout.VIEW_W)
	var vh: float = float(Layout.VIEW_H)
	## —— 左上生命板 ——
	var panel := get_node_or_null("HudPanel") as Panel
	if panel != null:
		panel.position = Vector2(12, 8)
		panel.size = Vector2(220, 58)
		var shell: StyleBoxFlat = UiTheme.panel_flat(Color(0.06, 0.05, 0.08, 0.88), Color(0.72, 0.56, 0.32, 0.95), 5, 3)
		panel.add_theme_stylebox_override("panel", shell)
	_style_bar($HpChipBar as ProgressBar, Vector2(22, 22), Vector2(148, 12), Color(0.48, 0.18, 0.2, 0.92), Color(0.32, 0.2, 0.16, 1.0))
	_style_bar($HpBar as ProgressBar, Vector2(22, 22), Vector2(148, 12), Color(0.92, 0.3, 0.34, 1.0), Color(0.55, 0.35, 0.22, 1.0))
	_style_bar($ResolveBar as ProgressBar, Vector2(22, 42), Vector2(148, 10), Color(0.42, 0.64, 1.0, 1.0), Color(0.32, 0.4, 0.55, 1.0))
	_place_label($HpLabel as Label, Vector2(176, 18), 12, Color(1.0, 0.93, 0.88, 1.0), Vector2(52, 16))
	_place_label($ResolveLabel as Label, Vector2(176, 38), 11, Color(0.82, 0.9, 1.0, 1.0), Vector2(52, 14))
	_ensure_vital_caption("HpCaption", "生命", Vector2(22, 8), Color(0.95, 0.68, 0.62, 0.95))
	_ensure_vital_caption("ResolveCaption", "战意", Vector2(22, 34), Color(0.68, 0.78, 1.0, 0.9))
	## —— 左下技能坞 ——
	var skill_y: float = vh - 68.0
	var skill_panel := get_node_or_null("SkillPanel") as Panel
	if skill_panel != null:
		skill_panel.position = Vector2(12, skill_y)
		skill_panel.size = Vector2(188, 56)
		var sk: StyleBoxFlat = UiTheme.panel_flat(Color(0.05, 0.05, 0.08, 0.9), Color(0.55, 0.44, 0.28, 0.9), 5, 2)
		skill_panel.add_theme_stylebox_override("panel", sk)
	_place_icon($Skill0Icon as TextureRect, Vector2(24, skill_y + 10), 30)
	_place_icon($Skill1Icon as TextureRect, Vector2(100, skill_y + 10), 30)
	_place_label($Skill0Label as Label, Vector2(22, skill_y + 40), 10, Color(0.85, 0.88, 0.92, 0.95), Vector2(40, 14))
	_place_label($Skill1Label as Label, Vector2(96, skill_y + 40), 10, Color(0.85, 0.88, 0.92, 0.95), Vector2(40, 14))
	var dash := get_node_or_null("DashChargesLabel") as Label
	if dash != null:
		_place_label(dash, Vector2(208, skill_y + 18), 12, Color(0.9, 0.84, 0.7, 0.95), Vector2(96, 18))
	## —— 遗物 / 祝福条（生命板正下，左对齐条带） ——
	var relics := get_node_or_null("RelicRow") as HBoxContainer
	if relics != null:
		relics.position = Vector2(12, 74)
		relics.custom_minimum_size = Vector2(280, 24)
		relics.add_theme_constant_override("separation", 4)
	var boons := get_node_or_null("BoonRow") as HBoxContainer
	if boons != null:
		boons.position = Vector2(12, 102)
		boons.custom_minimum_size = Vector2(280, 24)
		boons.add_theme_constant_override("separation", 4)
	## —— 顶中 Boss ——
	var boss_w := 280.0
	var boss_x: float = (vw - boss_w) * 0.5
	_style_bar($BossBar as ProgressBar, Vector2(boss_x, 14), Vector2(boss_w, 12), Color(0.86, 0.26, 0.48, 1.0), Color(0.55, 0.28, 0.4, 1.0))
	var boss_l := $BossLabel as Label
	if boss_l != null:
		_place_label(boss_l, Vector2(boss_x, 28), 12, Color(1.0, 0.88, 0.72, 1.0), Vector2(boss_w, 18))
		boss_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var frame := get_node_or_null("BossFrame") as Panel
	if frame == null:
		frame = Panel.new()
		frame.name = "BossFrame"
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(frame)
		move_child(frame, $BossBar.get_index())
	frame.position = Vector2(boss_x - 8.0, 8)
	frame.size = Vector2(boss_w + 16.0, 42)
	var bf: StyleBoxFlat = UiTheme.panel_flat(Color(0.05, 0.03, 0.07, 0.62), Color(0.9, 0.58, 0.34, 0.8), 5, 2)
	frame.add_theme_stylebox_override("panel", bf)
	frame.visible = $BossBar.visible
	## —— 右上：徽记在小地图左侧，避免叠在地图上 ——
	var sigil_x: float = vw - 168.0
	_place_icon($SigilIcon as TextureRect, Vector2(sigil_x, 8), 20)
	_place_label($SigilLabel as Label, Vector2(sigil_x + 24.0, 8), 13, Color(1.0, 0.9, 0.55, 1.0), Vector2(56, 20))
	_place_label($MapLabel as Label, Vector2(sigil_x - 150.0, 8), 12, Color(0.88, 0.86, 0.78, 0.95), Vector2(140, 18))
	_place_label($RouteNodes as Label, Vector2(sigil_x - 150.0, 26), 11, Color(0.7, 0.72, 0.78, 0.9), Vector2(140, 16))
	_place_label($RoomHint as Label, Vector2(boss_x, 56), 12, Color(0.92, 0.86, 0.72, 0.92), Vector2(boss_w, 18))
	var room_hint := get_node_or_null("RoomHint") as Label
	if room_hint != null:
		room_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title := get_node_or_null("RoomTitle") as Label
	if title != null:
		title.position = Vector2((vw - 420.0) * 0.5, 78)
		title.size = Vector2(420, 32)
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82, 1.0))
	_place_key_hint(get_node_or_null("KeyHint") as Label)
	## 小地图外框由 _refresh_room_minimap 每帧对齐右上


func _ensure_vital_caption(node_name: String, text: String, at: Vector2, color: Color) -> void:
	var lab := get_node_or_null(node_name) as Label
	if lab == null:
		lab = Label.new()
		lab.name = node_name
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lab)
	lab.text = text
	lab.position = at
	lab.add_theme_font_size_override("font_size", 9)
	lab.add_theme_color_override("font_color", color)


func _place_label(lab: Label, at: Vector2, font_size: int, color: Color, size: Vector2 = Vector2.ZERO) -> void:
	if lab == null:
		return
	lab.position = at
	lab.add_theme_font_size_override("font_size", font_size)
	lab.add_theme_color_override("font_color", color)
	if size != Vector2.ZERO:
		lab.size = size


func _place_icon(icon: TextureRect, at: Vector2, px: float) -> void:
	if icon == null:
		return
	icon.position = at
	icon.custom_minimum_size = Vector2(px, px)
	icon.size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _style_bar(bar: ProgressBar, at: Vector2, size: Vector2, fill: Color, track_border: Color) -> void:
	if bar == null:
		return
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	bar.position = at
	bar.custom_minimum_size = size
	bar.size = size
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiTheme.bar_track(track_border))
	bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(fill))


func _add_icon(node_name: String, path: String, at: Vector2) -> void:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.position = at
	icon.custom_minimum_size = Vector2(16, 16)
	icon.size = Vector2(16, 16)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = load(path) as Texture2D
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
