extends CanvasLayer

## 事件房：从 event_catalog 抽一条二选一。选后立即生效并清房开门。

var resolved: bool = false
var _choice: int = -1
var _event: Dictionary = {}


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	var rng: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("event")
	_event = preload("res://scripts/rooms/event_catalog.gd").pick(rng)
	if _event.is_empty():
		_event = {
			"id": "spring_rest",
			"title": "泉边低语",
			"body": "泉水波动。",
			"choice0": "回血",
			"choice1": "受伤换遗物",
			"kind": "heal_vs_relic",
		}
	_build_ui()


func _build_ui() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var cfg := preload("res://scripts/rooms/room_content.gd").config()
	var root := Control.new()
	root.name = "Root"
	Layout.fill_parent(root)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.55)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	root.add_child(panel)
	var title := Label.new()
	title.name = "Title"
	title.text = str(_event.get("title", "事件"))
	title.add_theme_font_size_override("font_size", 16)
	panel.add_child(title)
	var body := Label.new()
	body.name = "Body"
	body.text = str(_event.get("body", ""))
	body.add_theme_font_size_override("font_size", 13)
	panel.add_child(body)
	var a := Button.new()
	a.name = "Choice0"
	a.text = "1  %s" % _choice0_label(cfg)
	a.pressed.connect(func() -> void: choose(0))
	panel.add_child(a)
	var b := Button.new()
	b.name = "Choice1"
	b.text = "2  %s" % str(_event.get("choice1", "选项二"))
	b.pressed.connect(func() -> void: choose(1))
	panel.add_child(b)
	_layout_event(panel)


func _choice0_label(cfg: LevelsConfig) -> String:
	var kind := str(_event.get("kind", ""))
	if kind == "heal_vs_relic":
		return "回血 +%d" % int(cfg.event_heal_amount)
	return str(_event.get("choice0", "选项一"))


func _unhandled_input(event: InputEvent) -> void:
	if resolved:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_1):
		choose(0)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_2:
		choose(1)
		get_viewport().set_input_as_handled()


func choose(index: int) -> void:
	if resolved or not Run.active:
		return
	resolved = true
	_choice = index
	_apply(index)
	visible = false
	var parent := get_parent()
	if parent != null and parent.has_method("set_content_pending"):
		parent.call("set_content_pending", false)
	if Run.has_method("complete_content_room"):
		Run.complete_content_room()


func chosen_index() -> int:
	return _choice


func event_id() -> String:
	return str(_event.get("id", ""))


## 测试/调试：强制指定事件定义（在 choose 前调用）。
func force_event(ev: Dictionary) -> void:
	if resolved:
		return
	_event = ev.duplicate(true)
	var panel := get_node_or_null("Root/Panel") as Panel
	if panel == null:
		return
	var title := panel.get_node_or_null("Title") as Label
	var body := panel.get_node_or_null("Body") as Label
	var a := panel.get_node_or_null("Choice0") as Button
	var b := panel.get_node_or_null("Choice1") as Button
	if title:
		title.text = str(_event.get("title", "事件"))
	if body:
		body.text = str(_event.get("body", ""))
	var cfg := preload("res://scripts/rooms/room_content.gd").config()
	if a:
		a.text = "1  %s" % _choice0_label(cfg)
	if b:
		b.text = "2  %s" % str(_event.get("choice1", "选项二"))
	_layout_event(panel)


func _layout_event(panel: Panel) -> void:
	if panel == null:
		return
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var inner_w := 460.0
	var title := panel.get_node_or_null("Title") as Label
	var body := panel.get_node_or_null("Body") as Label
	var a := panel.get_node_or_null("Choice0") as Button
	var b := panel.get_node_or_null("Choice1") as Button
	var body_h := Layout.text_block_height(body, inner_w, 36.0)
	var content_h := 16.0 + 26.0 + 8.0 + body_h + 16.0 + 40.0 + 16.0
	Layout.fit_popup(panel, inner_w + 32.0, content_h, 160.0)
	Layout.anchor_top_strip(title, 16, 12, 16, 26)
	Layout.anchor_top_strip(body, 16, 44, 16, body_h)
	if a != null:
		a.anchor_left = 0.0
		a.anchor_right = 0.5
		a.anchor_top = 1.0
		a.anchor_bottom = 1.0
		a.offset_left = 16.0
		a.offset_right = -6.0
		a.offset_top = -56.0
		a.offset_bottom = -16.0
	if b != null:
		b.anchor_left = 0.5
		b.anchor_right = 1.0
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.offset_left = 6.0
		b.offset_right = -16.0
		b.offset_top = -56.0
		b.offset_bottom = -16.0


func _apply(index: int) -> void:
	var cfg := preload("res://scripts/rooms/room_content.gd").config()
	var kind := str(_event.get("kind", "heal_vs_relic"))
	match kind:
		"heal_vs_relic":
			if index == 0:
				_heal(cfg.event_heal_amount)
			else:
				_risk_relic(cfg)
		"offer_vs_take":
			if index == 0:
				if Run.try_spend_sigils(15):
					_heal(cfg.event_heal_amount)
			else:
				Run.add_sigils(20)
		"resolve_vs_heal":
			if index == 0:
				Run.add_resolve(25)
			else:
				_heal(int(cfg.event_heal_amount * 0.6))
		"boon_vs_loot":
			if index == 0:
				_grant_boon()
			else:
				_risk_relic(cfg)
				Run.add_sigils(12)
		"stat_vs_gamble":
			if index == 0:
				Run.add_stat("vigor", 1)
			else:
				Run.add_sigils(18)
				if preload("res://scripts/rooms/room_content.gd").content_rng("event_gamble").randf() < 0.35:
					_hurt(12.0)
		"letter_vs_heal":
			if index == 0:
				var Letter = preload("res://scripts/story/letter_catalog.gd")
				var rng: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("event_letter")
				Letter.try_discover_from_chest(rng)
			else:
				_heal(cfg.event_heal_amount)
		"might_pain_vs_heal":
			if index == 0:
				Run.add_stat("might", 1)
				_hurt(cfg.event_risk_hp_cost)
			else:
				_heal(cfg.event_heal_amount)
		"eye_vs_relic":
			if index == 0:
				if Run.relic_stacks("relic_eye") <= 0:
					Run.add_relic("relic_eye")
				else:
					Run.add_sigils(15)
			else:
				_grant_relic()
		_:
			if index == 0:
				_heal(cfg.event_heal_amount)
			else:
				_risk_relic(cfg)


func _heal(amount: float) -> void:
	if Run.has_method("heal_player"):
		Run.heal_player(amount)
	else:
		Run.call("_heal", amount)


func _hurt(amount: float) -> void:
	var body := Run.bound_player()
	if body != null:
		body.hp = maxf(1.0, body.hp - amount)


func _risk_relic(cfg: LevelsConfig) -> void:
	_hurt(cfg.event_risk_hp_cost)
	if cfg.event_risk_gives_relic:
		_grant_relic()


func _grant_relic() -> void:
	var rng: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("event")
	var relic_id := "relic_greed"
	if Run.has_method("pick_relic_id"):
		relic_id = str(Run.call("pick_relic_id", rng))
	Run.add_relic(relic_id)


func _grant_boon() -> void:
	if Run.has_method("roll_boon_card"):
		var card: Dictionary = Run.call("roll_boon_card", "event")
		if not card.is_empty() and Run.has_method("add_boon"):
			Run.add_boon(str(card.get("boon_id", "")), str(card.get("rarity", "common")))
