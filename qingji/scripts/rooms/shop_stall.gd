extends Node2D

## 商店：商品花本局徽记购买。可随时「离开」关闭 UI（不挡继续门）。

var goods: Array = []
var _bought: Array[bool] = []
var _buttons: Array[Button] = []
var _layer: CanvasLayer
var _relic_id: String = "relic_greed"
var _open: bool = true


func _ready() -> void:
	var cfg := preload("res://scripts/rooms/room_content.gd").config()
	var rng: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("shop")
	if Run.has_method("pick_relic_id"):
		_relic_id = str(Run.call("pick_relic_id", rng))
	## 回血常驻 + 遗物常驻（同 seed 可复现）+ 第 3 栏随机（属性/战意/祝福/第二遗物）。
	goods = [
		{"id": "heal", "title": "回血 +%d" % int(cfg.shop_heal_amount), "cost": cfg.shop_heal_cost},
		{"id": "relic", "title": "遗物", "cost": cfg.shop_relic_cost, "relic_id": _relic_id},
	]
	var pool: Array = [
		{"id": "stat", "title": "属性 +%d" % cfg.shop_stat_amount, "cost": cfg.shop_stat_cost, "stat": cfg.shop_stat_name, "amount": cfg.shop_stat_amount},
		{"id": "resolve", "title": "战意 +30", "cost": 25, "resolve": 30},
	]
	if Run.has_method("roll_boon_card"):
		var boon_card: Dictionary = Run.call("roll_boon_card", "shop")
		if not boon_card.is_empty():
			pool.append({
				"id": "boon",
				"title": "祝福·%s" % str(boon_card.get("title", "?")),
				"cost": 40,
				"boon_id": str(boon_card.get("boon_id", "")),
				"rarity": str(boon_card.get("rarity", "common")),
			})
	var relic2 := _relic_id
	if Run.has_method("pick_relic_id"):
		relic2 = str(Run.call("pick_relic_id", rng))
	if relic2 != _relic_id:
		pool.append({"id": "relic", "title": "遗物·备", "cost": cfg.shop_relic_cost + 10, "relic_id": relic2})
	var idx := rng.randi_range(0, pool.size() - 1)
	goods.append(pool[idx])
	_bought.clear()
	for _i in goods.size():
		_bought.append(false)
	_build_ui()
	_refresh()


func buy(index: int) -> bool:
	if index < 0 or index >= goods.size():
		return false
	if _bought[index]:
		return false
	var cost := int(goods[index]["cost"])
	if not Run.try_spend_sigils(cost):
		return false
	_bought[index] = true
	_apply(goods[index])
	_refresh()
	preload("res://scripts/audio/audio_manager.gd").cue("pickup")
	return true


func is_bought(index: int) -> bool:
	return index >= 0 and index < _bought.size() and _bought[index]


func goods_snapshot() -> Array:
	return goods.duplicate(true)


func close_ui() -> void:
	_open = false
	if _layer != null:
		_layer.visible = false
	preload("res://scripts/audio/audio_manager.gd").cue("ui_cancel")


func open_ui() -> void:
	_open = true
	if _layer != null:
		_layer.visible = true
	_refresh()


func _apply(item: Dictionary) -> void:
	var id := str(item.get("id", ""))
	match id:
		"heal":
			var cfg := preload("res://scripts/rooms/room_content.gd").config()
			if Run.has_method("heal_player"):
				Run.heal_player(cfg.shop_heal_amount)
			else:
				Run.call("_heal", cfg.shop_heal_amount)
		"relic":
			Run.add_relic(str(item.get("relic_id", _relic_id)))
		"stat":
			Run.add_stat(str(item.get("stat", "might")), int(item.get("amount", 1)))
		"resolve":
			Run.add_resolve(int(item.get("resolve", 30)))
		"boon":
			if Run.has_method("add_boon"):
				Run.add_boon(str(item.get("boon_id", "")), str(item.get("rarity", "common")))


func _build_ui() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	_layer = CanvasLayer.new()
	_layer.name = "ShopUI"
	_layer.layer = 20
	add_child(_layer)
	var root := Control.new()
	root.name = "Root"
	Layout.fill_parent(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.72)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	panel.clip_contents = true
	root.add_child(panel)
	var title := Label.new()
	title.text = "商店"
	title.add_theme_font_size_override("font_size", 16)
	panel.add_child(title)
	var list := Layout.ensure_scroll_vbox(panel, "List", Rect2(12, 40, 200, 80))
	list.add_theme_constant_override("separation", 6)
	for i in goods.size():
		var btn := Button.new()
		btn.name = "Good%d" % i
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(buy.bind(i))
		list.add_child(btn)
		_buttons.append(btn)
	var leave := Button.new()
	leave.name = "LeaveBtn"
	leave.text = "离开商店"
	leave.custom_minimum_size = Vector2(160, 32)
	var styles: Dictionary = UiTheme.station_style(UiTheme.gold())
	leave.add_theme_stylebox_override("normal", styles["normal"])
	leave.add_theme_stylebox_override("hover", styles["hover"])
	leave.add_theme_stylebox_override("pressed", styles["pressed"])
	leave.pressed.connect(close_ui)
	panel.add_child(leave)
	var n := maxi(goods.size(), 1)
	var content_h := 44.0 + float(n) * 42.0 + 56.0
	Layout.fit_popup(panel, 420.0, content_h, 180.0)
	Layout.anchor_top_strip(title, 16, 8, 16, 24)
	Layout.anchor_box(list.get_parent(), 16, 40, 16, 56)
	Layout.anchor_bottom_center(leave, 160, 32, 12)
	## Esc / ui_cancel 也可关
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev.is_action_pressed("ui_cancel"):
			close_ui()
			root.accept_event()
	)


func _refresh() -> void:
	if not _open:
		return
	for i in goods.size():
		if i >= _buttons.size():
			continue
		var item: Dictionary = goods[i]
		var cost := int(item["cost"])
		var label := "%s  -%d" % [str(item["title"]), cost]
		if str(item.get("id", "")) == "relic":
			label = "遗物(%s)  -%d" % [str(item.get("relic_id", "")), cost]
		if _bought[i]:
			label = "%s  [已购]" % str(item["title"])
			_buttons[i].disabled = true
			_buttons[i].modulate = Color(0.5, 0.5, 0.5, 1.0)
		else:
			_buttons[i].disabled = Run.sigils < cost
			_buttons[i].modulate = Color.WHITE
		_buttons[i].text = label


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		## F/Esc：离开商店
		if event.is_action_pressed("ui_cancel"):
			close_ui()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not is_inside_tree() or not _open:
		return
	_refresh()
