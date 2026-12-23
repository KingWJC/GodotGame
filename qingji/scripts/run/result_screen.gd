class_name ResultScreen
extends Control

## 结算页停 2 秒（120 帧）后回营地。保留节点名与时序。面板锚点居中。

const HOLD_FRAMES := 120
const PANEL_W := 560.0

var _frames: int = 0
var _layout_key: String = ""
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_control(self)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := Panel.new()
	panel.name = "ResultPanel"
	add_child(panel)
	## 契约节点名必须是本 Control 的直接子节点（smoke_boss get_node）。
	_label("TitleLabel", 22)
	_label("KillsLabel", 14)
	_label("FloorLabel", 14)
	_label("RoomsLabel", 14)
	_label("BuildLabel", 13)
	_label("SigilLabel", 14)
	_label("UnlockLabel", 13)
	_hint = _label("HintLabel", 13)
	_hint.modulate = Color(0.85, 0.78, 0.68, 1.0)
	($TitleLabel as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)
	preload("res://scripts/audio/audio_manager.gd").cue("ui_accept")
	refresh()


func _process(_delta: float) -> void:
	refresh()
	var key := "%s|%s|%s|%s" % [
		$TitleLabel.text, $BuildLabel.text, $UnlockLabel.text, str($UnlockLabel.visible),
	]
	if key != _layout_key:
		_layout_key = key
		_place_result()
	if Run.skip_result_departure:
		return
	_frames += 1
	if _frames >= HOLD_FRAMES:
		set_process(false)
		Run.end_run()
		get_tree().change_scene_to_file("res://scenes/hub/hub.tscn")
		var host := get_parent()
		queue_free()
		if host is CanvasLayer:
			host.queue_free()


func refresh() -> void:
	var victory := Run.result_victory
	var region := int(Run.region_index)
	## 阶段3：区2 通关走 ending_resolver（unity/coexist/wander + 回落）。
	var Ending = preload("res://scripts/story/ending_resolver.gd")
	var ending_id := "default"
	if victory and region >= 2:
		ending_id = Ending.resolve_id()
	$TitleLabel.text = Ending.title_for(ending_id, victory, region)
	$TitleLabel.modulate = Color(0.55, 0.9, 0.6, 1.0) if victory else Color(0.95, 0.45, 0.45, 1.0)
	$KillsLabel.text = "击杀 %d" % int(Run.run_stats.get("kills", 0))
	$FloorLabel.text = "层数 %d" % Run.floor
	var node_id := str(Run.room_node_id)
	if node_id.is_empty():
		$RoomsLabel.text = "房间 %d" % int(Run.run_stats.get("rooms_cleared", 0))
	else:
		$RoomsLabel.text = "区域%d %s · 清房 %d" % [region, node_id, int(Run.run_stats.get("rooms_cleared", 0))]
	$BuildLabel.text = Run.build_summary()
	$SigilLabel.text = "徽记 %d" % Run.sigils
	## 败北时 UnlockLabel 必须隐藏（smoke_boss：visible == victory）。
	$UnlockLabel.visible = victory
	if _hint != null:
		_hint.visible = not victory
		_hint.text = "挚友：伤不致命就行。火还在，再试一次。" if not victory else ""
	if victory and region >= 2:
		$UnlockLabel.text = Ending.unlock_text(ending_id)
	elif victory:
		$UnlockLabel.text = "残垣一域已清。徽记已记入营地。"
	else:
		$UnlockLabel.text = ""


func _place_result() -> void:
	var Layout = preload("res://scripts/ui/ui_layout.gd")
	var pad := 22.0
	var gap := 8.0
	var inner_w := PANEL_W - pad * 2.0
	var rows: Array[Label] = [
		$TitleLabel, $KillsLabel, $FloorLabel, $RoomsLabel, $BuildLabel, $SigilLabel, $UnlockLabel,
	]
	if _hint != null:
		rows.append(_hint)
	var heights: Array[float] = []
	var content_h := pad
	for lab in rows:
		var min_h := 32.0 if lab == $TitleLabel else 20.0
		var h := Layout.text_block_height(lab, inner_w, min_h)
		heights.append(h)
		if h > 0.0:
			content_h += h + gap
	content_h += pad
	var panel := $ResultPanel as Panel
	var size := Layout.fit_popup(panel, PANEL_W, content_h, 180.0)
	var origin := Vector2((Layout.VIEW_W - size.x) * 0.5, (Layout.VIEW_H - size.y) * 0.5)
	var cursor := pad
	for i in rows.size():
		var lab := rows[i]
		lab.position = origin + Vector2(pad, cursor)
		lab.size = Vector2(size.x - pad * 2.0, heights[i])
		if heights[i] > 0.0:
			cursor += heights[i] + gap


func _label(node_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.94, 0.9, 0.82, 1.0))
	add_child(label)
	return label


func _exit_tree() -> void:
	## dismiss 时只 free 本节点，顺带清掉 CanvasLayer 壳。
	var host := get_parent()
	if host is CanvasLayer and is_instance_valid(host) and not host.is_queued_for_deletion():
		host.queue_free()
