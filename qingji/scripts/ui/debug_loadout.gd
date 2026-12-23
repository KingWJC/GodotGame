extends Control

## 调试 Boss：全部武器/技能/祝福/遗物台可选，确认后直接进 Boss。不写营地存档。

const WEAPONS: PackedStringArray = ["sword", "dagger", "spear", "axe"]
const SKILLS: PackedStringArray = ["sk_shot", "sk_whirl", "sk_thrust", "sk_blink", "sk_guard", "sk_roar"]
const RELICS: PackedStringArray = [
	"relic_leech", "relic_ember", "relic_rage", "relic_greed", "relic_plume",
	"relic_thorns", "relic_eye", "relic_echo", "relic_momentum", "relic_second_wind",
]
const PERMS: PackedStringArray = ["perm_hp", "perm_damage", "perm_dash"]
const PERM_KEY := {"perm_hp": "hp", "perm_damage": "damage", "perm_dash": "dash"}
const SLOT_CN := {
	"light": "轻击",
	"heavy": "重击",
	"skill0": "技能Q",
	"skill1": "技能E",
	"dash": "翻滚",
	"limit": "破限",
}

var _weapon: String = "sword"
var _skills: Array[String] = []
var _boon_by_slot: Dictionary = {}
var _boon_slot: Dictionary = {}
var _weapon_buttons: Dictionary = {}
var _skill_buttons: Dictionary = {}
var _boon_buttons: Dictionary = {}
var _relic_buttons: Dictionary = {}
var _perm_buttons: Dictionary = {}


func _ready() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	Layout.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply_to_control(self)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.03, 0.88)
	Layout.fill_parent(dim)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := Panel.new()
	panel.name = "Panel"
	Layout.fit_popup(panel, Layout.VIEW_W - 32.0, Layout.VIEW_H - 32.0, 400.0)
	add_child(panel)
	var title := Label.new()
	title.text = "调试 Boss · 自由搭配"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65, 1.0))
	panel.add_child(title)
	Layout.anchor_top_strip(title, 16, 10, 16, 26)
	var hint := Label.new()
	hint.text = "武器 1 把 · 技能最多 2 · 祝福每槽 1 · 遗物与永久强化可多选。不写入营地存档。"
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(0.75, 0.72, 0.66, 1.0)
	panel.add_child(hint)
	Layout.anchor_top_strip(hint, 16, 36, 16, 18)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 8)
	panel.add_child(columns)
	Layout.anchor_box(columns, 12, 60, 12, 56)
	columns.add_child(_make_column("武器", _fill_weapons))
	columns.add_child(_make_column("技能", _fill_skills))
	columns.add_child(_make_column("祝福", _fill_boons))
	columns.add_child(_make_column("遗物台", _fill_relics))
	var back := Button.new()
	back.text = "返回"
	back.pressed.connect(queue_free)
	panel.add_child(back)
	back.anchor_left = 0.0
	back.anchor_right = 0.0
	back.anchor_top = 1.0
	back.anchor_bottom = 1.0
	back.offset_left = 16.0
	back.offset_right = 140.0
	back.offset_top = -44.0
	back.offset_bottom = -12.0
	var go := Button.new()
	go.text = "直接打 Boss"
	var styles: Dictionary = UiTheme.station_style(UiTheme.gold())
	go.add_theme_stylebox_override("normal", styles["normal"])
	go.add_theme_stylebox_override("hover", styles["hover"])
	go.add_theme_stylebox_override("pressed", styles["pressed"])
	go.pressed.connect(_depart)
	panel.add_child(go)
	Layout.anchor_bottom_center(go, 200, 36, 10)


func _make_column(title_text: String, fill: Callable) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.6, 1.0))
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	fill.call(list)
	return box


func _fill_weapons(list: VBoxContainer) -> void:
	for wid in WEAPONS:
		var btn := _toggle(list, _res_name("res://data/weapons/%s.tres" % wid, wid), wid == _weapon)
		_weapon_buttons[wid] = btn
		btn.toggled.connect(_on_weapon.bind(wid))


func _fill_skills(list: VBoxContainer) -> void:
	for sid in SKILLS:
		var btn := _toggle(list, _res_name("res://data/skills/%s.tres" % sid, sid), false)
		_skill_buttons[sid] = btn
		btn.toggled.connect(_on_skill.bind(sid))


func _fill_boons(list: VBoxContainer) -> void:
	var found: Array[Dictionary] = []
	for patron_id: String in ["patron_thorn", "patron_frost", "patron_stone", "patron_wild"]:
		var dir := DirAccess.open("res://data/boons/%s" % patron_id)
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".tres"):
				var boon := load("res://data/boons/%s/%s" % [patron_id, fname]) as BoonDef
				if boon != null and boon.id != "":
					found.append({"id": boon.id, "slot": boon.slot, "name": boon.display_name})
			fname = dir.get_next()
		dir.list_dir_end()
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if str(a["slot"]) == str(b["slot"]):
			return str(a["name"]) < str(b["name"])
		return str(a["slot"]) < str(b["slot"])
	)
	for entry: Dictionary in found:
		var bid := str(entry["id"])
		var slot := str(entry["slot"])
		_boon_slot[bid] = slot
		var label := "%s · %s" % [str(SLOT_CN.get(slot, slot)), str(entry["name"])]
		var btn := _toggle(list, label, false)
		_boon_buttons[bid] = btn
		btn.toggled.connect(_on_boon.bind(bid))


func _fill_relics(list: VBoxContainer) -> void:
	for rid in RELICS:
		var btn := _toggle(list, _res_name("res://data/relics/%s.tres" % rid, rid), false)
		_relic_buttons[rid] = btn
	for pid in PERMS:
		var Labels = preload("res://scripts/ui/item_labels.gd")
		var btn := _toggle(list, Labels.display_name(pid), false)
		_perm_buttons[pid] = btn


func _toggle(list: VBoxContainer, text: String, on: bool) -> Button:
	var btn := Button.new()
	btn.toggle_mode = true
	btn.button_pressed = on
	btn.text = text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	btn.custom_minimum_size = Vector2(0, 28)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(btn)
	return btn


func _res_name(path: String, fallback_id: String) -> String:
	if ResourceLoader.exists(path):
		var res := load(path) as Resource
		if res != null and str(res.get("display_name")) != "":
			return str(res.get("display_name"))
	return preload("res://scripts/ui/item_labels.gd").display_name(fallback_id)


func _on_weapon(pressed: bool, wid: String) -> void:
	if not pressed:
		(_weapon_buttons[wid] as Button).button_pressed = true
		return
	_weapon = wid
	for key in _weapon_buttons.keys():
		if str(key) != wid:
			(_weapon_buttons[key] as Button).set_pressed_no_signal(false)


func _on_skill(pressed: bool, sid: String) -> void:
	if pressed:
		if _skills.size() >= 2:
			var old := _skills[0]
			_skills.remove_at(0)
			(_skill_buttons[old] as Button).set_pressed_no_signal(false)
		_skills.append(sid)
	else:
		_skills.erase(sid)


func _on_boon(pressed: bool, bid: String) -> void:
	var slot := str(_boon_slot.get(bid, ""))
	if pressed:
		if _boon_by_slot.has(slot):
			var old := str(_boon_by_slot[slot])
			if old != bid and _boon_buttons.has(old):
				(_boon_buttons[old] as Button).set_pressed_no_signal(false)
		_boon_by_slot[slot] = bid
	elif str(_boon_by_slot.get(slot, "")) == bid:
		_boon_by_slot.erase(slot)


func _depart() -> void:
	var relics: Array = []
	for key in _relic_buttons.keys():
		if (_relic_buttons[key] as Button).button_pressed:
			relics.append(str(key))
	relics.sort()
	var boons: Array = []
	for slot in _boon_by_slot.keys():
		boons.append(str(_boon_by_slot[slot]))
	var perms := {}
	for key in _perm_buttons.keys():
		if (_perm_buttons[key] as Button).button_pressed:
			perms[str(PERM_KEY.get(str(key), ""))] = true
	Run.start_run(int(Time.get_ticks_msec()) % 100000 + 3)
	Run.debug_permanents = perms
	Run.debug_loadout = {
		"weapon": _weapon,
		"skills": _skills.duplicate(),
		"relics": relics,
		"boons": boons,
	}
	Run.debug_start_floor = 7
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")
