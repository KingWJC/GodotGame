extends ColorRect

## HUD 下层暗角。强度来自 visual.tres。


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color(1, 1, 1, 1)
	var shader := load("res://assets/shaders/vignette.gdshader") as Shader
	if shader == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var cfg := load("res://data/config/visual.tres")
	var strength := 0.55
	if cfg != null and cfg.get("vignette_strength") != null:
		strength = float(cfg.vignette_strength)
	mat.set_shader_parameter("strength", strength)
	material = mat
