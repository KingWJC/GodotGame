extends Node2D

## 营地：暗金主题商店 / 石碑交互。保留契约节点名与 _open_shop / _depart。
## H8：三 NPC 对话、纪念品、信物卡、残破书信。

var _shop_kind: String = ""
var _pending_buy: String = ""
var _dialogue: DialoguePanel
var _pending_depart: bool = false


func _ready() -> void:
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	AudioCue.cue_bgm_key("hub")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_canvas_layer($UI)
	_ensure_hub_atmosphere()
	_rebuild_shop_chrome()
	$UI/WeaponRack.pressed.connect(_hub_press.bind("weapon"))
	$UI/SkillStone.pressed.connect(_hub_press.bind("skill"))
	$UI/RelicTable.pressed.connect(_hub_press.bind("relic"))
	$UI/DepartDoor.pressed.connect(func() -> void:
		AudioCue.cue("ui_accept")
		_begin_depart()
	)
	$UI/ShopPanel/CloseShop.pressed.connect(func() -> void:
		AudioCue.cue("ui_cancel")
		_close_shop()
	)
	_wire_hub_hover()
	_style_hub_chrome()
	_ensure_confirm()
	_ensure_story_ui()
	_raise_hub_overlays()
	_refresh()
	call_deferred("_auto_story_on_enter")


func _hub_press(kind: String) -> void:
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
	_open_shop(kind)


func _wire_hub_hover() -> void:
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	for path: String in ["WeaponRack", "SkillStone", "RelicTable", "DepartDoor"]:
		var b := $UI.get_node_or_null(path) as BaseButton
		if b != null:
			b.mouse_entered.connect(func() -> void: AudioCue.cue("ui_hover"))
			b.focus_mode = Control.FOCUS_ALL


func _style_hub_chrome() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	$UI/Title.add_theme_font_size_override("font_size", 22)
	$UI/Title.add_theme_color_override("font_color", Color(0.96, 0.9, 0.72, 1.0))
	$UI/Title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$UI/Title.position = Vector2(0, 16)
	$UI/Title.size = Vector2(Layout.VIEW_W, 32)
	## 徽记徽章
	var sigil := $UI/SigilLabel as Label
	sigil.add_theme_font_size_override("font_size", 13)
	sigil.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55, 1.0))
	sigil.position = Vector2(16, 12)
	sigil.size = Vector2(160, 28)
	## 三列石碑；出发钮居中靠下，避开同伴行与底栏。
	var col_w := 220.0
	var c0 := _hub_col_x(0, 3, col_w)
	var c1 := _hub_col_x(1, 3, col_w)
	var c2 := _hub_col_x(2, 3, col_w)
	_style_station($UI/WeaponRack as Button, "武器架", Color(0.85, 0.55, 0.35), Vector2(c0, 64), col_w, 56)
	_style_station($UI/SkillStone as Button, "技能碑", Color(0.55, 0.75, 0.95), Vector2(c1, 64), col_w, 56)
	_style_station($UI/RelicTable as Button, "遗物台", Color(0.75, 0.55, 0.95), Vector2(c2, 64), col_w, 56)
	var depart_w := 220.0
	_style_station($UI/DepartDoor as Button, "出发 →", Color(0.95, 0.72, 0.32), Vector2((Layout.VIEW_W - depart_w) * 0.5, 408), depart_w, 48)
	## 底栏提示，不与出发钮重叠
	var hint := $UI.get_node_or_null("HubHint") as Label
	if hint == null:
		hint = Label.new()
		hint.name = "HubHint"
		$UI.add_child(hint)
	hint.text = "选一处石碑强化 · 再启程"
	var bar: Rect2 = Layout.bottom_bar_rect()
	hint.position = bar.position
	hint.size = bar.size
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6, 0.9))
	hint.clip_text = true


func _hub_col_x(index: int, count: int, col_w: float, gap: float = 24.0) -> float:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var total := col_w * float(count) + gap * float(count - 1)
	return (Layout.VIEW_W - total) * 0.5 + float(index) * (col_w + gap)


func _style_station(b: Button, text: String, accent: Color, pos: Vector2, width: float = 220.0, height: float = 56.0) -> void:
	if b == null:
		return
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var styles: Dictionary = UiTheme.station_style(accent)
	b.text = text
	b.position = pos
	b.custom_minimum_size = Vector2(width, height)
	b.size = Vector2(width, height)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	b.add_theme_stylebox_override("normal", styles["normal"])
	b.add_theme_stylebox_override("hover", styles["hover"])
	b.add_theme_stylebox_override("pressed", styles["pressed"])
	b.add_theme_stylebox_override("focus", styles["hover"])


func _rebuild_shop_chrome() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var panel := $UI/ShopPanel as Panel
	## 仅用中心锚点，禁止再写 position（会与锚点打架）
	OverlayHost.center_panel(panel, Vector2(560, 220))
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var shell: StyleBoxFlat = UiTheme.panel_flat(Color(0.08, 0.06, 0.09, 0.98), UiTheme.gold(), 4, 4)
	_margins_box(shell, 8, 8)
	panel.add_theme_stylebox_override("panel", shell)
	## 顶栏色带
	if panel.get_node_or_null("HeaderBar") == null:
		var bar := ColorRect.new()
		bar.name = "HeaderBar"
		bar.color = Color(0.16, 0.1, 0.08, 1.0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(bar)
		panel.move_child(bar, 0)
		var line := ColorRect.new()
		line.name = "GoldLine"
		line.color = Color(0.92, 0.74, 0.38, 0.85)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(line)
	Layout.anchor_top_strip(panel.get_node("HeaderBar"), 4, 4, 4, 36)
	Layout.anchor_top_strip(panel.get_node("GoldLine"), 4, 40, 4, 2)
	var close := panel.get_node("CloseShop") as Button
	close.text = "✕"
	close.custom_minimum_size = Vector2(40, 28)
	Layout.anchor_top_right(close, 40, 28, 8, 8)
	panel.clip_contents = true
	## 列表锚在顶栏之下，宽度跟随面板
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(12, 52, 200, 80))
	Layout.anchor_box(list.get_parent(), 12, 50, 12, 12)
	list.add_theme_constant_override("separation", 6)
	## 全屏压暗层（商店打开时显示）
	if $UI.get_node_or_null("ShopDim") == null:
		var dim := ColorRect.new()
		dim.name = "ShopDim"
		dim.color = Color(0.02, 0.01, 0.03, 0.72)
		Layout.fill_parent(dim)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		dim.visible = false
		dim.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed:
				_close_shop()
		)
		$UI.add_child(dim)
		$UI.move_child(dim, $UI.get_node("ShopPanel").get_index())


func _margins_box(box: StyleBoxFlat, h: int, v: int) -> void:
	box.content_margin_left = float(h)
	box.content_margin_right = float(h)
	box.content_margin_top = float(v)
	box.content_margin_bottom = float(v)


func _ensure_hub_atmosphere() -> void:
	if get_node_or_null("CanvasModulate") == null:
		var modulate := CanvasModulate.new()
		modulate.name = "CanvasModulate"
		var cfg := load("res://data/config/visual.tres")
		modulate.color = Color(0.72, 0.68, 0.78, 1.0)
		if cfg != null and cfg.get("canvas_modulate") != null:
			modulate.color = cfg.canvas_modulate.darkened(0.05)
		add_child(modulate)
	if $UI.get_node_or_null("Vignette") == null:
		var vignette := (load("res://scripts/ui/vignette.gd") as GDScript).new() as ColorRect
		vignette.name = "Vignette"
		$UI.add_child(vignette)
		$UI.move_child(vignette, 0)
	if get_node_or_null("HubLights") == null:
		var lights := Node2D.new()
		lights.name = "HubLights"
		add_child(lights)
		var tex := _soft_tex()
		for spot: Vector2 in [Vector2(120, 160), Vector2(520, 160), Vector2(320, 220)]:
			var light := PointLight2D.new()
			light.position = spot
			light.color = Color(1.0, 0.7, 0.4, 1.0)
			light.energy = 0.85
			light.texture = tex
			light.texture_scale = 1.8
			lights.add_child(light)
	## 地面装饰：三座石碑底座（程序色块，占位美术）
	if get_node_or_null("HubPlinths") == null:
		var host := Node2D.new()
		host.name = "HubPlinths"
		host.z_index = -1
		add_child(host)
		for at: Vector2 in [Vector2(104, 140), Vector2(320, 140), Vector2(536, 140)]:
			var plinth := Polygon2D.new()
			plinth.polygon = PackedVector2Array([
				Vector2(-40, -8), Vector2(40, -8), Vector2(34, 18), Vector2(-34, 18),
			])
			plinth.color = Color(0.18, 0.14, 0.16, 0.85)
			plinth.position = at
			host.add_child(plinth)


func _ensure_confirm() -> void:
	## 全屏确认层：不透明底 + 居中卡，避免透出列表。
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var root := $UI.get_node_or_null("ConfirmLayer") as Control
	if root == null:
		root = Control.new()
		root.name = "ConfirmLayer"
		root.visible = false
		Layout.fill_parent(root)
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		$UI.add_child(root)
		var dim := ColorRect.new()
		dim.name = "Dim"
		dim.color = Color(0.02, 0.01, 0.03, 0.78)
		Layout.fill_parent(dim)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(dim)
		var panel := Panel.new()
		panel.name = "ConfirmBuy"
		OverlayHost.center_panel(panel, Vector2(300, 120))
		var UiTheme = load("res://scripts/ui/ui_theme.gd")
		var shell: StyleBoxFlat = UiTheme.panel_flat(Color(0.1, 0.08, 0.1, 1.0), UiTheme.gold(), 4, 5)
		_margins_box(shell, 12, 10)
		panel.add_theme_stylebox_override("panel", shell)
		root.add_child(panel)
		var lab := Label.new()
		lab.name = "ConfirmLabel"
		lab.position = Vector2(16, 14)
		lab.size = Vector2(268, 44)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 13)
		panel.add_child(lab)
		var yes := Button.new()
		yes.name = "Yes"
		yes.text = "确认购买"
		yes.position = Vector2(24, 70)
		yes.custom_minimum_size = Vector2(120, 32)
		yes.pressed.connect(_confirm_buy)
		panel.add_child(yes)
		var no := Button.new()
		no.name = "No"
		no.text = "取消"
		no.position = Vector2(160, 70)
		no.custom_minimum_size = Vector2(110, 32)
		no.pressed.connect(func() -> void:
			preload("res://scripts/audio/audio_manager.gd").cue("ui_cancel")
			_pending_buy = ""
			root.visible = false
		)
		panel.add_child(no)
	## 兼容旧路径：ShopPanel 下若有 ConfirmBuy 则隐藏不用
	var legacy := $UI/ShopPanel.get_node_or_null("ConfirmBuy")
	if legacy != null:
		legacy.visible = false


func _refresh() -> void:
	$UI/SigilLabel.text = "◆ 徽记  %d" % Meta.sigil
	_fill_shop()


func _raise_hub_overlays() -> void:
	## 弹层必须压在 NPC/石碑按钮之上（后添加的同级 Control 会盖住先添加的）。
	var ui := $UI
	var order: PackedStringArray = [
		"ShopDim", "ShopPanel", "ConfirmLayer",
		"KeepsakePanel", "SigilPanel", "LetterArchive", "DialoguePanel",
	]
	for name: String in order:
		var n := ui.get_node_or_null(name)
		if n != null:
			ui.move_child(n, ui.get_child_count() - 1)


func _open_shop(kind: String) -> void:
	_shop_kind = kind
	var dim := $UI.get_node_or_null("ShopDim") as CanvasItem
	if dim != null:
		dim.visible = true
	$UI/ShopPanel.visible = true
	_raise_hub_overlays()
	var title := $UI/ShopPanel.get_node_or_null("ShopTitle") as Label
	if title == null:
		title = Label.new()
		title.name = "ShopTitle"
		$UI/ShopPanel.add_child(title)
	var LayoutOpen = preload("res://scripts/ui/ui_layout.gd")
	LayoutOpen.anchor_top_strip(title, 16, 8, 56, 28)
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65, 1.0))
	match kind:
		"weapon":
			title.text = "武器架"
		"skill":
			title.text = "技能碑"
		"relic":
			title.text = "遗物台 · 永久强化"
		_:
			title.text = "商店"
	_fill_shop()


func _close_shop() -> void:
	$UI/ShopPanel.visible = false
	var dim := $UI.get_node_or_null("ShopDim") as CanvasItem
	if dim != null:
		dim.visible = false
	_pending_buy = ""
	var confirm := $UI.get_node_or_null("ConfirmLayer")
	if confirm != null:
		confirm.visible = false


func _shop_list() -> VBoxContainer:
	var panel := $UI/ShopPanel as Panel
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(12, 52, 200, 80))
	Layout.anchor_box(list.get_parent(), 12, 50, 12, 12)
	return list


func _fill_shop() -> void:
	var list := _shop_list()
	for child in list.get_children():
		child.queue_free()
	if _shop_kind.is_empty():
		return
	var Labels = preload("res://scripts/ui/item_labels.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	for item_id: String in Meta.CATALOG:
		var entry: Dictionary = Meta.CATALOG[item_id]
		var entry_kind := str(entry["kind"])
		## 永久强化挂遗物台，禁止混进武器架（早期 MVP 误挂 weapon）。
		var shown := entry_kind == _shop_kind or (_shop_kind == "relic" and entry_kind == "permanent")
		if not shown:
			continue
		var owned := Meta.is_unlocked(item_id) or Meta.has_permanent(Meta._permanent_key(item_id))
		var cost := int(entry["cost"])
		var affordable := Meta.sigil >= cost
		var dn: String = Labels.display_name(item_id)
		var desc: String = Labels.description(item_id)
		var equipped_wpn := _shop_kind == "weapon" and owned and str(Meta.weapon_equipped) == item_id
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2(0, 48)
		row.add_theme_stylebox_override("panel", UiTheme.row_style(owned))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		## 图标框
		var icon_wrap := PanelContainer.new()
		icon_wrap.custom_minimum_size = Vector2(36, 36)
		var icon_bg: StyleBoxFlat = UiTheme.panel_flat(Color(0.06, 0.05, 0.07, 1.0), Color(0.45, 0.36, 0.22, 1.0), 2, 0)
		icon_wrap.add_theme_stylebox_override("panel", icon_bg)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = _icon_for(entry_kind, item_id)
		icon_wrap.add_child(icon)
		h.add_child(icon_wrap)
		## 名称 + 说明
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 2)
		var name_l := Label.new()
		name_l.text = dn
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
		col.add_child(name_l)
		var desc_l := Label.new()
		desc_l.text = desc if desc != "" else "—"
		desc_l.add_theme_font_size_override("font_size", 10)
		desc_l.add_theme_color_override("font_color", Color(0.7, 0.66, 0.6, 1.0))
		col.add_child(desc_l)
		h.add_child(col)
		## 价格 / 已解锁（武器可装备）
		if owned:
			if _shop_kind == "weapon":
				var eq := Button.new()
				eq.text = "装备中" if equipped_wpn else "装备"
				eq.custom_minimum_size = Vector2(78, 32)
				eq.disabled = equipped_wpn
				eq.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7, 1.0) if equipped_wpn else Color(0.95, 0.9, 0.7, 1.0))
				eq.pressed.connect(func() -> void:
					Meta.equip_weapon(item_id)
					Meta.save()
					preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
					_fill_shop()
					_refresh()
				)
				h.add_child(eq)
			else:
				var owned_l := Label.new()
				owned_l.text = "已解锁"
				owned_l.add_theme_font_size_override("font_size", 11)
				owned_l.add_theme_color_override("font_color", Color(0.55, 0.7, 0.55, 1.0))
				owned_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				h.add_child(owned_l)
		else:
			var buy := Button.new()
			buy.text = "%d ◆" % cost
			buy.custom_minimum_size = Vector2(78, 32)
			buy.add_theme_stylebox_override("normal", UiTheme.cost_pill_style(affordable))
			buy.add_theme_stylebox_override("hover", UiTheme.cost_pill_style(affordable))
			buy.add_theme_stylebox_override("pressed", UiTheme.cost_pill_style(affordable))
			buy.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65, 1.0) if affordable else Color(0.95, 0.55, 0.5, 1.0))
			buy.disabled = not affordable
			buy.pressed.connect(_ask_buy.bind(item_id))
			buy.mouse_entered.connect(func() -> void:
				preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
			)
			if desc != "":
				buy.tooltip_text = desc
			h.add_child(buy)
		list.add_child(row)
	_fit_shop_panel()


func _fit_list_host(list: VBoxContainer, width: float, row_h: float) -> void:
	if list == null or list.get_parent() == null:
		return
	var panel := list.get_parent().get_parent() as Control
	if panel == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var n := maxi(list.get_child_count(), 1)
	var content_h := 44.0 + float(n) * row_h + 56.0
	Layout.fit_popup(panel, width, content_h, 168.0)
	Layout.anchor_box(list.get_parent(), 16, 40, 16, 52)
	for c in panel.get_children():
		if c is Label:
			Layout.anchor_top_strip(c as Control, 16, 8, 16, 24)
			break
	for c in panel.get_children():
		if c is Button:
			Layout.anchor_bottom_center(c as Control, 140, 32, 12)
	for c in list.get_children():
		if c is Control:
			var row := c as Control
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.custom_minimum_size.x = 0.0


func _fit_shop_panel() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var panel := $UI/ShopPanel as Panel
	var list := panel.find_child("List", true, false) as VBoxContainer
	var n := 1
	if list != null:
		n = maxi(list.get_child_count(), 1)
		for c in list.get_children():
			if c is Control:
				(c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content_h := 56.0 + float(n) * 54.0 + 16.0
	Layout.fit_popup(panel, 560.0, content_h, 168.0)
	if panel.get_node_or_null("HeaderBar") != null:
		Layout.anchor_top_strip(panel.get_node("HeaderBar"), 4, 4, 4, 36)
		Layout.anchor_top_strip(panel.get_node("GoldLine"), 4, 40, 4, 2)
	Layout.anchor_top_right(panel.get_node("CloseShop"), 40, 28, 8, 8)
	var title := panel.get_node_or_null("ShopTitle") as Label
	if title != null:
		Layout.anchor_top_strip(title, 16, 8, 56, 28)
	if list != null:
		Layout.anchor_box(list.get_parent(), 12, 50, 12, 12)


func _ask_buy(item_id: String) -> void:
	_pending_buy = item_id
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
	var layer := $UI.get_node("ConfirmLayer") as Control
	layer.visible = true
	_raise_hub_overlays()
	var Labels = preload("res://scripts/ui/item_labels.gd")
	var lab := layer.get_node("ConfirmBuy/ConfirmLabel") as Label
	lab.text = "确认以  %d 徽记\n购买「%s」？" % [int(Meta.CATALOG[item_id]["cost"]), Labels.display_name(item_id)]
	var LayoutBuy = preload("res://scripts/ui/ui_layout.gd")
	var confirm := layer.get_node("ConfirmBuy") as Panel
	var inner_w := 320.0
	var text_h := LayoutBuy.text_block_height(lab, inner_w, 40.0)
	var confirm_h := 16.0 + text_h + 12.0 + 36.0 + 16.0
	LayoutBuy.fit_popup(confirm, inner_w + 32.0, confirm_h, 120.0)
	LayoutBuy.anchor_top_strip(lab, 16, 12, 16, text_h)
	var yes := layer.get_node("ConfirmBuy/Yes") as Button
	yes.anchor_left = 0.0
	yes.anchor_right = 0.0
	yes.anchor_top = 1.0
	yes.anchor_bottom = 1.0
	yes.offset_left = 16.0
	yes.offset_right = 148.0
	yes.offset_top = -44.0
	yes.offset_bottom = -12.0
	var no := layer.get_node("ConfirmBuy/No") as Button
	no.anchor_left = 1.0
	no.anchor_right = 1.0
	no.anchor_top = 1.0
	no.anchor_bottom = 1.0
	no.offset_left = -142.0
	no.offset_right = -16.0
	no.offset_top = -44.0
	no.offset_bottom = -12.0
	if yes != null:
		yes.grab_focus()


func _confirm_buy() -> void:
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
	if _pending_buy != "":
		Meta.try_purchase(_pending_buy)
	_pending_buy = ""
	$UI/ConfirmLayer.visible = false
	_refresh()


func _buy(item_id: String) -> void:
	## 保留旧入口：直接购买。
	Meta.try_purchase(item_id)
	_refresh()


func _begin_depart() -> void:
	## 出发前强制打开纪念品选择（1 个/局）。
	_pending_depart = true
	_open_keepsake_panel(true)


func _depart() -> void:
	## 武器匠首次出发旁白（可跳过）。
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var smith_line = Director.pick("npc_smith", "first_depart")
	if smith_line != null and _dialogue != null and not Meta.has_dialogue_flag("dlg_smith_depart"):
		_dialogue.finished.connect(_finish_depart_after_dlg, CONNECT_ONE_SHOT)
		_dialogue.open_def(smith_line)
		return
	_finish_depart_after_dlg(null)


func _finish_depart_after_dlg(_def: Resource) -> void:
	_pending_depart = false
	Run.start_run(int(Time.get_ticks_msec()) % 100000 + 1)
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")


func _ensure_story_ui() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	## 三 NPC：石碑下方。阶段同伴在工具行之下、出发钮之上，互不重叠。
	var col_w := 220.0
	_add_npc_btn("NpcFriend", "同族挚友", Vector2(_hub_col_x(0, 3, col_w), 140), Color(0.55, 0.85, 0.55), _talk_friend, col_w, 44)
	_add_npc_btn("NpcSmith", "武器匠", Vector2(_hub_col_x(1, 3, col_w), 140), Color(0.85, 0.6, 0.4), _talk_smith, col_w, 44)
	_add_npc_btn("NpcBoon", "祝福使者", Vector2(_hub_col_x(2, 3, col_w), 140), Color(0.7, 0.55, 0.95), _talk_boon, col_w, 44)
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var companions: Array = []
	if Director.phase2_companions_unlocked():
		companions.append(["NpcRock", "岩山叛离者", Color(0.75, 0.62, 0.4), _talk_rock])
		companions.append(["NpcLight", "出走圣骑", Color(0.95, 0.9, 0.65), _talk_light])
		companions.append(["NpcRival", "寒霜宿敌", Color(0.55, 0.7, 0.95), _talk_rival])
	if Director.phase3_unlocked():
		companions.append(["NpcWanderer", "流浪骑士", Color(0.55, 0.55, 0.62), _talk_wanderer])
	_place_companion_row(companions)
	## 信件档案 + 纪念品入口（夹在主 NPC 与同伴行之间）
	if $UI.get_node_or_null("LetterBtn") == null:
		var letter := Button.new()
		letter.name = "LetterBtn"
		letter.text = "信件档案"
		letter.position = Vector2(_hub_col_x(0, 3, 220.0, 24.0), 204)
		letter.custom_minimum_size = Vector2(220, 36)
		letter.size = Vector2(220, 36)
		letter.pressed.connect(_open_letter_archive)
		$UI.add_child(letter)
	if $UI.get_node_or_null("KeepsakeBtn") == null:
		var keep := Button.new()
		keep.name = "KeepsakeBtn"
		keep.text = "纪念品"
		keep.position = Vector2(_hub_col_x(1, 3, 220.0, 24.0), 204)
		keep.custom_minimum_size = Vector2(220, 36)
		keep.size = Vector2(220, 36)
		keep.pressed.connect(func() -> void: _open_keepsake_panel(false))
		$UI.add_child(keep)
	if $UI.get_node_or_null("SigilCardBtn") == null:
		var sc := Button.new()
		sc.name = "SigilCardBtn"
		sc.text = "氏族信物"
		sc.position = Vector2(_hub_col_x(2, 3, 220.0, 24.0), 204)
		sc.custom_minimum_size = Vector2(220, 36)
		sc.size = Vector2(220, 36)
		sc.pressed.connect(_open_sigil_panel)
		$UI.add_child(sc)
	if _dialogue == null:
		_dialogue = DialoguePanel.new()
		_dialogue.name = "DialoguePanel"
		$UI.add_child(_dialogue)
	_raise_hub_overlays()


func _place_companion_row(companions: Array) -> void:
	## 同伴行 y=198，出发钮 y=268。人数 3 或 4 时均分列宽，不压出发钮。
	if companions.is_empty():
		return
	var n := companions.size()
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var gap := 16.0
	var w: float = minf(220.0, (float(Layout.VIEW_W) - 48.0 - gap * float(n - 1)) / float(n))
	var total := w * float(n) + gap * float(n - 1)
	var x0: float = (float(Layout.VIEW_W) - total) * 0.5
	for i in n:
		var spec: Array = companions[i]
		var pos := Vector2(x0 + float(i) * (w + gap), 268)
		_add_npc_btn(str(spec[0]), str(spec[1]), pos, spec[2], spec[3], w, 44)


func _add_npc_btn(node_name: String, text: String, pos: Vector2, accent: Color, cb: Callable, width: float = 220.0, height: float = 44.0) -> void:
	if $UI.get_node_or_null(node_name) != null:
		return
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = pos
	b.clip_contents = true
	b.custom_minimum_size = Vector2(width, height)
	b.size = Vector2(width, height)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var styles: Dictionary = UiTheme.station_style(accent)
	b.add_theme_stylebox_override("normal", styles["normal"])
	b.add_theme_stylebox_override("hover", styles["hover"])
	b.add_theme_stylebox_override("pressed", styles["pressed"])
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
		cb.call()
	)
	b.mouse_entered.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
	)
	$UI.add_child(b)
	## 半身像小像
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var npc_id := "npc_friend"
	match node_name:
		"NpcSmith":
			npc_id = "npc_smith"
		"NpcBoon":
			npc_id = "npc_boon"
		"NpcRock":
			npc_id = "npc_rock"
		"NpcLight":
			npc_id = "npc_light"
		"NpcRival":
			npc_id = "npc_rival"
		"NpcWanderer":
			npc_id = "npc_wanderer"
	var info: Dictionary = Director.npc_info(npc_id)
	var tex_path := str(info.get("portrait", ""))
	if ResourceLoader.exists(tex_path):
		var face := TextureRect.new()
		face.name = "Face"
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face.texture = load(tex_path) as Texture2D
		## 先忽略贴图最小尺寸，再钉死 24×24，避免 64px 原图撑破按钮盖住文字。
		face.custom_minimum_size = Vector2(24, 24)
		face.size = Vector2(24, 24)
		face.position = Vector2(6, 6)
		b.add_child(face)
		for key: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = styles[key] as StyleBoxFlat
			if box != null:
				box.content_margin_left = 32.0
				b.add_theme_stylebox_override(key, box)


func _auto_story_on_enter() -> void:
	if _dialogue == null or _dialogue.is_open():
		return
	## 首局教程提示（可跳过）；之后走挚友自动对话。
	if Meta.runs_played <= 0 and not Meta.has_dialogue_flag("tutorial_hub_seen"):
		_show_tutorial_tip()
		return
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick_friend_on_enter()
	if def != null:
		_dialogue.open_def(def)
	## 清掉一次性 last_result，避免反复自动播
	Meta.last_result = ""
	Meta.save()


func _show_tutorial_tip() -> void:
	if $UI.get_node_or_null("TutorialTip") != null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var layer := CanvasLayer.new()
	layer.name = "TutorialTip"
	layer.layer = 60
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	$UI.add_child(layer)
	var root := Control.new()
	Layout.fill_parent(root)
	layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.04, 0.72)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var panel := Panel.new()
	root.add_child(panel)
	var title := Label.new()
	title.text = "启程须知"
	title.add_theme_font_size_override("font_size", 16)
	panel.add_child(title)
	var body := Label.new()
	body.text = "WASD 移动 · 空格翻滚（2 充能）\n鼠标左键轻击连段 · 右键蓄力重击\n翻滚中点左键 = 冲刺斩\nQ/E 技能 · Esc 暂停\n清房后选奖励与下一扇门；两区 Boss 后结算回营。"
	body.add_theme_font_size_override("font_size", 13)
	panel.add_child(body)
	var inner_w := 440.0
	var body_h := Layout.text_block_height(body, inner_w, 80.0)
	var panel_h := 16.0 + 28.0 + 8.0 + body_h + 12.0 + 36.0 + 16.0
	Layout.fit_popup(panel, inner_w + 32.0, panel_h, 180.0)
	Layout.anchor_top_strip(title, 16, 12, 16, 28)
	Layout.anchor_top_strip(body, 16, 44, 16, body_h)
	var ok := Button.new()
	ok.text = "明白了（Enter）"
	Layout.anchor_bottom_center(ok, 200, 36, 14)
	ok.pressed.connect(func() -> void:
		Meta.set_dialogue_flag("tutorial_hub_seen", true)
		Meta.save()
		layer.queue_free()
		## 教程关闭后再播挚友（若有）
		var Director = preload("res://scripts/story/dialogue_director.gd")
		var def = Director.pick_friend_on_enter()
		if def != null and _dialogue != null:
			_dialogue.open_def(def)
		Meta.last_result = ""
		Meta.save()
	)
	panel.add_child(ok)
	_raise_hub_overlays()


func _talk_friend() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var Letter = preload("res://scripts/story/letter_def.gd")
	var def = Director.pick_for_npc("npc_friend")
	if def != null and str(def.get("id")) == "friend_hub" and Letter.is_read() and not Meta.has_dialogue_flag("dlg_friend_letter_hint"):
		var hint = Director.pick("npc_friend", "letter_hint")
		if hint != null:
			def = hint
	if def != null:
		_dialogue.open_def(def)


func _talk_rock() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick_for_npc("npc_rock")
	if def != null:
		_dialogue.open_def(def)


func _talk_light() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick_for_npc("npc_light")
	if def != null:
		_dialogue.open_def(def)


func _talk_rival() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick_for_npc("npc_rival")
	if def != null:
		_dialogue.open_def(def)


func _talk_wanderer() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick_for_npc("npc_wanderer")
	if def != null:
		_dialogue.open_def(def)


func _talk_smith() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick("npc_smith", "hub_visit")
	if Meta.is_unlocked("dagger") or Meta.is_unlocked("spear") or Meta.is_unlocked("axe"):
		var unlock = Director.pick("npc_smith", "unlock_weapon")
		if unlock != null:
			def = unlock
	if def != null:
		_dialogue.open_def(def)


func _talk_boon() -> void:
	var Director = preload("res://scripts/story/dialogue_director.gd")
	var def = Director.pick("npc_boon", "hub_visit")
	if Meta.runs_played > 0 and Meta.has_dialogue_flag("ever_got_boon"):
		var first_boon = Director.pick("npc_boon", "first_boon")
		if first_boon != null:
			def = first_boon
	if def != null:
		_dialogue.open_def(def)


func _open_letter() -> void:
	## 兼容旧名：打开档案列表。
	_open_letter_archive()


func _open_letter_archive() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	var existing := $UI.get_node_or_null("LetterArchive") as Control
	if existing != null:
		existing.visible = true
		var panel_ex := existing.get_node("Panel") as Panel
		var list_ex := Layout.ensure_scroll_vbox(panel_ex, "List", Rect2(16, 40, 368, 190))
		_fill_letter_archive(list_ex)
		_raise_hub_overlays()
		return
	var root := Control.new()
	root.name = "LetterArchive"
	Layout.fill_parent(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.75)
	Layout.fill_parent(dim)
	root.add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	panel.clip_contents = true
	OverlayHost.center_panel(panel, Vector2(400, 280))
	root.add_child(panel)
	var title := Label.new()
	title.text = "信件档案（氏族线索）"
	title.position = Vector2(16, 10)
	title.add_theme_font_size_override("font_size", 14)
	panel.add_child(title)
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(16, 40, 368, 190))
	list.add_theme_constant_override("separation", 4)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(150, 240)
	close.custom_minimum_size = Vector2(100, 28)
	close.pressed.connect(func() -> void: root.visible = false)
	panel.add_child(close)
	_fill_letter_archive(list)
	_raise_hub_overlays()


func _fill_letter_archive(list: VBoxContainer) -> void:
	if list == null:
		return
	for c in list.get_children():
		c.queue_free()
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	var found: PackedStringArray = Catalog.found_ids()
	if found.is_empty():
		var empty := Label.new()
		empty.text = "尚未发现信件。宝箱中或可拾得残页。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(0, 40)
		list.add_child(empty)
		_fit_list_host(list, 520.0, 36.0)
		return
	for id: String in found:
		var L: Dictionary = Catalog.by_id(id)
		var row := Button.new()
		row.text = "%s · %s" % [str(L.get("clan", "?")), str(L.get("title", id))]
		row.custom_minimum_size = Vector2(350, 28)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.pressed.connect(func() -> void:
			Catalog.mark_read(id)
			if _dialogue != null:
				_dialogue.open_raw(str(L.get("title")), "res://assets/art/props/scroll.png", PackedStringArray([str(L.get("body"))]))
		)
		list.add_child(row)
	_fit_list_host(list, 520.0, 36.0)


func _open_keepsake_panel(for_depart: bool) -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var existing := $UI.get_node_or_null("KeepsakePanel") as Control
	if existing != null:
		existing.visible = true
		var panel_ex := existing.get_node("Panel") as Panel
		var list_ex := Layout.ensure_scroll_vbox(panel_ex, "List", Rect2(16, 40, 328, 170))
		_fill_keepsake_list(list_ex, for_depart)
		_raise_hub_overlays()
		return
	var root := Control.new()
	root.name = "KeepsakePanel"
	Layout.fill_parent(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.75)
	Layout.fill_parent(dim)
	root.add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	panel.clip_contents = true
	OverlayHost.center_panel(panel, Vector2(360, 260))
	root.add_child(panel)
	var title := Label.new()
	title.text = "选择本局纪念品（1 个）"
	title.position = Vector2(16, 10)
	title.add_theme_font_size_override("font_size", 14)
	panel.add_child(title)
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(16, 40, 328, 170))
	list.add_theme_constant_override("separation", 4)
	var close := Button.new()
	close.text = "关闭" if not for_depart else "确认出发"
	close.position = Vector2(120, 220)
	close.custom_minimum_size = Vector2(120, 28)
	close.pressed.connect(func() -> void:
		root.visible = false
		if for_depart:
			if Meta.keepsake_equipped == "" and Meta.is_keepsake_unlocked("keep_starter_leaf"):
				Meta.equip_keepsake("keep_starter_leaf")
			_depart()
	)
	panel.add_child(close)
	_fill_keepsake_list(list, for_depart)
	_raise_hub_overlays()


func _fill_keepsake_list(list: VBoxContainer, for_depart: bool) -> void:
	if list == null:
		return
	for c in list.get_children():
		c.queue_free()
	var Catalog = preload("res://scripts/story/keepsake_catalog.gd")
	for def in Catalog.all_unlocked():
		var kid := str(def.get("id"))
		var row := Button.new()
		var mark := "◆" if Meta.keepsake_equipped == kid else "○"
		row.text = "%s %s — %s" % [mark, str(def.get("display_name")), str(def.get("description"))]
		row.custom_minimum_size = Vector2(320, 32)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.pressed.connect(func() -> void:
			Meta.equip_keepsake(kid)
			_fill_keepsake_list(list, for_depart)
			_refresh()
		)
		list.add_child(row)
	_fit_list_host(list, 520.0, 40.0)


func _open_sigil_panel() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	var existing := $UI.get_node_or_null("SigilPanel") as Control
	if existing != null:
		existing.visible = true
		var panel_ex := existing.get_node("Panel") as Panel
		var list_ex := Layout.ensure_scroll_vbox(panel_ex, "List", Rect2(16, 40, 368, 190))
		_fill_sigil_list(list_ex)
		_raise_hub_overlays()
		return
	var root := Control.new()
	root.name = "SigilPanel"
	Layout.fill_parent(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.75)
	Layout.fill_parent(dim)
	root.add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	panel.clip_contents = true
	OverlayHost.center_panel(panel, Vector2(400, 280))
	root.add_child(panel)
	var title := Label.new()
	title.text = "氏族信物（最多装备 3）"
	title.position = Vector2(16, 10)
	title.add_theme_font_size_override("font_size", 14)
	panel.add_child(title)
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(16, 40, 368, 190))
	list.add_theme_constant_override("separation", 4)
	var close := Button.new()
	close.text = "关闭"
	close.position = Vector2(150, 240)
	close.custom_minimum_size = Vector2(100, 28)
	close.pressed.connect(func() -> void: root.visible = false)
	panel.add_child(close)
	_fill_sigil_list(list)
	_raise_hub_overlays()


func _fill_sigil_list(list: VBoxContainer) -> void:
	if list == null:
		return
	for c in list.get_children():
		c.queue_free()
	Meta._ensure_sigil_catalog()
	for cid: String in ["card_vigor", "card_might", "card_dash", "card_sigil", "card_resolve"]:
		var def: Resource = Meta._sigil_catalog.get(cid)
		if def == null:
			continue
		var unlocked := Meta.is_sigil_card_unlocked(cid)
		var equipped := cid in Meta.sigil_cards_equipped
		var row := HBoxContainer.new()
		var lab := Label.new()
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.text = "%s  [%d◆] %s" % [str(def.get("display_name")), int(def.get("cost")), str(def.get("description"))]
		lab.add_theme_font_size_override("font_size", 11)
		row.add_child(lab)
		var btn := Button.new()
		if not unlocked:
			btn.text = "解锁"
			btn.pressed.connect(func() -> void:
				Meta.try_unlock_sigil_card(cid)
				_fill_sigil_list(list)
				_refresh()
			)
		elif equipped:
			btn.text = "卸下"
			btn.pressed.connect(func() -> void:
				Meta.unequip_sigil_card(cid)
				_fill_sigil_list(list)
			)
		else:
			btn.text = "装备"
			btn.pressed.connect(func() -> void:
				Meta.equip_sigil_card(cid)
				_fill_sigil_list(list)
			)
		btn.custom_minimum_size = Vector2(64, 28)
		row.add_child(btn)
		row.custom_minimum_size = Vector2(0, 32)
		list.add_child(row)
	_fit_list_host(list, 560.0, 40.0)


func _icon_for(kind: String, item_id: String) -> Texture2D:
	if kind == "relic":
		var def := load("res://data/relics/%s.tres" % item_id) as RelicDef
		if def != null and def.icon != null:
			return def.icon
		return load("res://assets/art/ui/icon_relic.png") as Texture2D
	if kind == "permanent":
		return load("res://assets/art/ui/icon_stat.png") as Texture2D
	if kind == "skill":
		## 技能用各自 FX 图，避免同一木桩图标。
		var Palette = preload("res://scripts/art/setting_palette.gd")
		var path := Palette.skill_icon_path(item_id)
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
		return load("res://assets/art/ui/icon_skill.png") as Texture2D
	if kind == "weapon":
		var path := "res://assets/art/ui/icon_weapon_sword.png"
		if item_id == "dagger":
			path = "res://assets/art/ui/icon_weapon_dagger.png"
		elif item_id == "spear":
			path = "res://assets/art/ui/icon_weapon_spear.png"
		elif item_id == "axe":
			path = "res://assets/art/ui/icon_weapon_axe.png"
		return load(path) as Texture2D
	return load("res://assets/art/ui/icon_stat.png") as Texture2D


func _soft_tex() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(31.5, 31.5)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x), float(y)).distance_to(center) / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(image)
