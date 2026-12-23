class_name RewardPicker
extends Control

## 清房三选一。保留 Card0/1/2、1/2/3、暂停、600 帧超时。全屏居中。

const RARITY_COLOR := {
	"common": Color(0.55, 0.6, 0.65, 1.0),
	"rare": Color(0.35, 0.55, 0.95, 1.0),
	"epic": Color(0.75, 0.45, 0.95, 1.0),
	"hero": Color(0.95, 0.75, 0.25, 1.0),
}
const KIND_COLOR := {
	"stat": Color(0.85, 0.7, 0.3, 1.0),
	"skill": Color(0.35, 0.75, 0.85, 1.0),
	"relic": Color(0.85, 0.45, 0.55, 1.0),
	"boon": Color(0.55, 0.85, 0.55, 1.0),
}
const CARD_SIZE := Vector2(240, 210)
const CARD_GAP := 20.0

var _timer_ring: ProgressBar
var _appear: float = 0.0
var _card_base_y: float = 100.0


func _ready() -> void:
	add_to_group("reward_picker")
	process_mode = Node.PROCESS_MODE_ALWAYS
	## 必须用满锚 + 零偏移；切勿写 offset_right=640（在 1280 窗口会缩成左半屏）。
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(dim)
	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "选择奖励"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 28.0
	title.offset_bottom = 52.0
	title.add_theme_font_size_override("font_size", 16)
	title.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(title)
	_timer_ring = ProgressBar.new()
	_timer_ring.name = "TimeoutBar"
	_timer_ring.show_percentage = false
	_timer_ring.max_value = float(Run.reward_timeout_frames)
	_timer_ring.value = float(Run.reward_timeout_frames)
	_timer_ring.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer_ring.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_timer_ring.offset_left = -100.0
	_timer_ring.offset_right = 100.0
	_timer_ring.offset_top = 56.0
	_timer_ring.offset_bottom = 64.0
	add_child(_timer_ring)
	var count := Run.reward_cards.size()
	var row_w := float(count) * CARD_SIZE.x + float(maxi(0, count - 1)) * CARD_GAP
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var start_x: float = (float(Layout.VIEW_W) - row_w) * 0.5
	_card_base_y = (Layout.VIEW_H - CARD_SIZE.y) * 0.5 + 8.0
	for index in count:
		var card: Dictionary = Run.reward_cards[index]
		var btn := _make_card(index, card)
		btn.position = Vector2(start_x + float(index) * (CARD_SIZE.x + CARD_GAP), _card_base_y + 12.0)
		btn.modulate.a = 0.0
		add_child(btn)


func _make_card(index: int, card: Dictionary) -> Button:
	var button := Button.new()
	button.name = "Card%d" % index
	button.custom_minimum_size = CARD_SIZE
	button.size = CARD_SIZE
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
		Run.choose_reward(index)
	)
	button.mouse_entered.connect(func() -> void:
		preload("res://scripts/audio/audio_manager.gd").cue("ui_hover")
	)
	var kind := str(card.get("kind", "stat"))
	var rarity := str(card.get("rarity", "common"))
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0.08, 0.1, 0.14, 0.95)
	border.border_color = RARITY_COLOR.get(rarity, RARITY_COLOR["common"])
	border.set_border_width_all(2)
	border.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", border)
	var hover := border.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.14, 0.18, 0.26, 0.98)
	hover.border_color = border.border_color.lightened(0.2)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var glow := ColorRect.new()
	glow.name = "Glow"
	glow.color = Color(border.border_color, 0.12)
	glow.position = Vector2(4, 4)
	glow.size = CARD_SIZE - Vector2(8, 8)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(glow)
	var icon := TextureRect.new()
	icon.position = Vector2((CARD_SIZE.x - 32.0) * 0.5, 16)
	icon.custom_minimum_size = Vector2(32, 32)
	icon.size = Vector2(32, 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = _icon_for_card(card)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	var key := Label.new()
	key.text = str(index + 1)
	key.position = Vector2(8, 8)
	key.add_theme_font_size_override("font_size", 16)
	key.modulate = KIND_COLOR.get(kind, Color.WHITE)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(key)
	var title := Label.new()
	title.text = str(card.get("title", "?"))
	title.position = Vector2(10, 52)
	title.size = Vector2(CARD_SIZE.x - 20.0, 36)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	var rarity_label := Label.new()
	rarity_label.text = _rarity_text(card)
	rarity_label.position = Vector2(10, 80)
	rarity_label.size = Vector2(CARD_SIZE.x - 20.0, 18)
	rarity_label.add_theme_font_size_override("font_size", 11)
	rarity_label.modulate = RARITY_COLOR.get(rarity, RARITY_COLOR["common"])
	rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(rarity_label)
	var detail := Label.new()
	detail.text = _detail_text(card)
	detail.position = Vector2(10, 112)
	detail.size = Vector2(CARD_SIZE.x - 20.0, 80)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	detail.modulate = Color(0.75, 0.8, 0.88, 1.0)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(detail)
	button.text = ""
	return button


func _icon_for(kind: String) -> Texture2D:
	match kind:
		"skill":
			return load("res://assets/art/fx/skill_plant_spike.png") as Texture2D
		"relic":
			return load("res://assets/art/ui/icon_relic.png") as Texture2D
		"boon":
			return load("res://assets/art/fx/skill_plant.png") as Texture2D
		_:
			return load("res://assets/art/ui/icon_stat.png") as Texture2D


func _icon_for_card(card: Dictionary) -> Texture2D:
	var kind := str(card.get("kind", ""))
	if kind == "skill":
		var sid := str(card.get("skill_id", card.get("id", "")))
		var Palette = preload("res://scripts/art/setting_palette.gd")
		var path := Palette.skill_icon_path(sid)
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	if kind == "relic":
		var rid := str(card.get("relic_id", ""))
		if rid != "":
			var def := load("res://data/relics/%s.tres" % rid) as RelicDef
			if def != null and def.icon != null:
				return def.icon
	if kind == "boon":
		var bid := str(card.get("boon_id", ""))
		var pid := str(card.get("patron_id", ""))
		if bid != "" and pid != "":
			var boon := load("res://data/boons/%s/%s.tres" % [pid, bid]) as BoonDef
			if boon != null and boon.icon != null:
				return boon.icon
		var patron := load("res://data/patrons/%s.tres" % pid) as PatronDef
		if patron != null and patron.icon != null:
			return patron.icon
	return _icon_for(kind)


func _rarity_text(card: Dictionary) -> String:
	var kind := str(card.get("kind", ""))
	var rarity := str(card.get("rarity", ""))
	if kind == "relic" and rarity == "":
		var rid := str(card.get("relic_id", ""))
		var def := load("res://data/relics/%s.tres" % rid) as RelicDef
		if def != null:
			rarity = def.rarity
	if rarity == "":
		rarity = "common"
	match rarity:
		"hero":
			return "英雄"
		"epic":
			return "史诗"
		"rare":
			return "稀有"
		_:
			return "普通"


func _detail_text(card: Dictionary) -> String:
	var kind := str(card.get("kind", ""))
	match kind:
		"stat":
			return "属性强化 · +%s" % str(card.get("amount", 2))
		"skill":
			var sid := str(card.get("skill_id", ""))
			if sid != "":
				var skill := load("res://data/skills/%s.tres" % sid) as SkillDef
				if skill != null:
					return skill.display_name
			return "习得技能"
		"relic":
			var rid := str(card.get("relic_id", ""))
			if rid != "":
				var def := load("res://data/relics/%s.tres" % rid) as RelicDef
				if def != null:
					if def.short_effect != "":
						return def.short_effect
					return def.description
			return "遗物"
		"boon":
			var bits: PackedStringArray = []
			var pname := str(card.get("patron_name", ""))
			if pname != "":
				bits.append(pname)
			var slot := str(card.get("slot", ""))
			if slot != "":
				bits.append("槽:%s" % slot)
			var hint := str(card.get("level_hint", ""))
			if hint != "":
				bits.append(hint)
			var short := str(card.get("short_effect", ""))
			if short != "":
				bits.append(short)
			return " · ".join(bits) if not bits.is_empty() else "阵营祝福"
		_:
			return str(card.get("rarity", ""))


func _process(delta: float) -> void:
	if not Run.reward_open or not Run.is_active_reward_ui(self):
		return
	Run.note_reward_frame()
	_appear = minf(1.0, _appear + delta * 4.0)
	for index in 3:
		var card := get_node_or_null("Card%d" % index) as Control
		if card == null:
			continue
		card.modulate.a = _appear
		card.position.y = lerpf(_card_base_y + 12.0, _card_base_y, _appear)
	if _timer_ring != null:
		var left := float(Run.reward_timeout_frames) - float(Run.get("_reward_frames"))
		_timer_ring.value = maxf(0.0, left)


func _input(event: InputEvent) -> void:
	if not Run.reward_open or not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_1, KEY_KP_1:
			Run.choose_reward(0)
		KEY_2, KEY_KP_2:
			Run.choose_reward(1)
		KEY_3, KEY_KP_3:
			Run.choose_reward(2)
