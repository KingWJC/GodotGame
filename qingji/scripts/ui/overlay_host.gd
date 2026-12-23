extends RefCounted

## 把全屏 UI 挂到 CanvasLayer，避免直接挂 Window 时在拉伸/黑边下落点偏移。


static func mount(node: Node, layer: int = 60) -> CanvasLayer:
	var host := CanvasLayer.new()
	host.layer = layer
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	host.name = "%sHost" % node.name
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(host)
	host.add_child(node)
	return host


static func center_panel(panel: Control, panel_size: Vector2) -> void:
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -panel_size.x * 0.5
	panel.offset_top = -panel_size.y * 0.5
	panel.offset_right = panel_size.x * 0.5
	panel.offset_bottom = panel_size.y * 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
