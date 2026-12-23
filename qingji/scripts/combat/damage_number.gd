extends Node2D

## 跳字对象池条目。上飘 0.6s；回收时隐藏，不 queue_free。

var _left: int = 0
var _step_y: float = 0.0
var _label: Label
var _armed: bool = false


func _ready() -> void:
	visible = false
	z_index = 20
	if _label == null:
		_label = Label.new()
		_label.name = "Value"
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2(-18, -18)
		_label.add_theme_font_size_override("font_size", 12)
		_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_label.add_theme_constant_override("outline_size", 2)
		add_child(_label)
	set_physics_process(false)


func arm(amount: float, is_crit: bool = false, style: StringName = &"") -> void:
	var feel := HitFeel.config()
	if _label == null:
		_ready()
	_label.text = "%.1f" % amount
	var kind := style
	if kind == &"" and is_crit:
		kind = &"crit"
	match kind:
		&"crit":
			_label.modulate = Color(1.0, 0.85, 0.35, 1.0)
			_label.scale = Vector2(1.2, 1.2)
		&"heal":
			_label.modulate = Color(0.45, 1.0, 0.55, 1.0)
			_label.scale = Vector2(1.05, 1.05)
		&"burn":
			_label.modulate = Color(1.0, 0.55, 0.25, 1.0)
			_label.scale = Vector2(1.0, 1.0)
		_:
			_label.modulate = Color(1, 1, 1, 1)
			_label.scale = Vector2.ONE
	_left = feel.float_frames
	_step_y = feel.float_rise / float(maxi(1, feel.float_frames))
	visible = true
	_armed = true
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if not _armed:
		return
	## 跳字不冻结在顿帧里，避免非攻击路径 Hitstop 无人 tick 导致永不回收。
	position.y -= _step_y
	_left -= 1
	if _left <= 0:
		_recycle()


func _recycle() -> void:
	_armed = false
	visible = false
	set_physics_process(false)
