extends RefCounted

## 逻辑分辨率 960×540；窗口 1920×1080（2× 整数缩放）。禁止写死半屏 offset。

const VIEW_W := 960.0
const VIEW_H := 540.0
const MARGIN := 16.0
const BOTTOM_BAR_H := 32.0


static func fill_parent(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ctrl.offset_left = 0.0
	ctrl.offset_top = 0.0
	ctrl.offset_right = 0.0
	ctrl.offset_bottom = 0.0


static func center_size(ctrl: Control, size: Vector2) -> void:
	if ctrl == null:
		return
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	OverlayHost.center_panel(ctrl, size)


static func bottom_bar_rect() -> Rect2:
	return Rect2(MARGIN, VIEW_H - BOTTOM_BAR_H - 4.0, VIEW_W - MARGIN * 2.0, BOTTOM_BAR_H)


static func content_max_bottom() -> float:
	## 主内容不得侵入底栏。
	return VIEW_H - BOTTOM_BAR_H - 8.0


static func clamp_panel_in_view(panel: Control, size: Vector2) -> void:
	## 保证面板完整落在逻辑视口内。
	fit_popup(panel, size.x, size.y, 80.0)


static func fit_popup(panel: Control, width: float, content_h: float, min_h: float = 140.0) -> Vector2:
	## 按内容宽高居中，并钳在视口边距内。返回实际尺寸。
	if panel == null:
		return Vector2.ZERO
	var max_w := VIEW_W - MARGIN * 2.0
	var max_h := VIEW_H - MARGIN * 2.0
	var w := clampf(width, 280.0, max_w)
	var h := clampf(content_h, min_h, max_h)
	center_size(panel, Vector2(w, h))
	return Vector2(w, h)


static func text_block_height(label: Label, width: float, min_h: float) -> float:
	if label == null or not label.visible:
		return 0.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font := label.get_theme_font("font")
	var fsize := label.get_theme_font_size("font_size")
	if font == null:
		return min_h
	var sz := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, fsize)
	return maxf(min_h, ceilf(sz.y) + 4.0)


static func anchor_box(ctrl: Control, left: float, top: float, right: float, bottom: float) -> void:
	## 相对父控件四边留白，父级变大时跟着变。
	if ctrl == null:
		return
	ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ctrl.offset_left = left
	ctrl.offset_top = top
	ctrl.offset_right = -right
	ctrl.offset_bottom = -bottom
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ctrl.grow_vertical = Control.GROW_DIRECTION_BOTH


static func anchor_top_strip(ctrl: Control, left: float, top: float, right: float, height: float) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_bottom = 0.0
	ctrl.offset_left = left
	ctrl.offset_top = top
	ctrl.offset_right = -right
	ctrl.offset_bottom = top + height
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH


static func anchor_top_right(ctrl: Control, width: float, height: float, right: float, top: float) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = 1.0
	ctrl.anchor_right = 1.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_bottom = 0.0
	ctrl.offset_left = -(right + width)
	ctrl.offset_right = -right
	ctrl.offset_top = top
	ctrl.offset_bottom = top + height


static func anchor_bottom_center(ctrl: Control, width: float, height: float, bottom: float) -> void:
	if ctrl == null:
		return
	ctrl.anchor_left = 0.5
	ctrl.anchor_right = 0.5
	ctrl.anchor_top = 1.0
	ctrl.anchor_bottom = 1.0
	ctrl.offset_left = -width * 0.5
	ctrl.offset_right = width * 0.5
	ctrl.offset_top = -(bottom + height)
	ctrl.offset_bottom = -bottom
	ctrl.grow_horizontal = Control.GROW_DIRECTION_BOTH


static func ensure_scroll_vbox(host: Control, vbox_name: String, rect: Rect2) -> VBoxContainer:
	## 把超长列表装进 ScrollContainer，禁止撑破面板。保留/创建名为 vbox_name 的 VBox。
	var scroll_name := "%sScroll" % vbox_name
	var scroll := host.get_node_or_null(scroll_name) as ScrollContainer
	var vbox := host.get_node_or_null(vbox_name) as VBoxContainer
	if scroll == null:
		scroll = ScrollContainer.new()
		scroll.name = scroll_name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.follow_focus = true
		host.add_child(scroll)
		if vbox != null and vbox.get_parent() != scroll:
			var keep_idx := vbox.get_index()
			vbox.get_parent().remove_child(vbox)
			scroll.add_child(vbox)
			host.move_child(scroll, keep_idx)
	if vbox == null:
		vbox = scroll.get_node_or_null(vbox_name) as VBoxContainer
	if vbox == null:
		vbox = VBoxContainer.new()
		vbox.name = vbox_name
		scroll.add_child(vbox)
	var stretched := scroll.anchor_right > scroll.anchor_left or scroll.anchor_bottom > scroll.anchor_top
	if not stretched:
		scroll.position = rect.position
		scroll.size = rect.size
	scroll.clip_contents = true
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.custom_minimum_size = Vector2(maxf(rect.size.x - 18.0, 80.0), 0.0)
	return vbox
