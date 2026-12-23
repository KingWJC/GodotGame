extends Node2D

## 房间氛围运行时：火把闪烁、玩家弱光、Boss 二阶段切色。不耗玩法 RNG。

var theme_id: String = "room_arena"
var _cfg: VisualConfig
var _torch_bases: Array[Dictionary] = []
var _player_light: PointLight2D
var _modulate: CanvasModulate
var _phase2_applied: bool = false
var _fog: Sprite2D
var _fog_base_a: float = 0.16


func setup(room_id: String, cfg: VisualConfig, modulate: CanvasModulate, fog: Sprite2D) -> void:
	theme_id = room_id
	_cfg = cfg
	_modulate = modulate
	_fog = fog
	if _fog != null:
		_fog_base_a = _fog.modulate.a
	name = "Ambient"
	_cache_torches()
	_ensure_player_light()


func register_torch(light: PointLight2D, base_energy: float) -> void:
	_torch_bases.append({"light": light, "base": base_energy})


func _cache_torches() -> void:
	_torch_bases.clear()
	var host := get_parent().get_node_or_null("Lighting") if get_parent() else null
	if host == null:
		return
	for child in host.get_children():
		if child is PointLight2D and str(child.name).begins_with("Torch"):
			_torch_bases.append({"light": child, "base": (child as PointLight2D).energy})


func _ensure_player_light() -> void:
	var host := get_parent().get_node_or_null("Lighting") if get_parent() else null
	if host == null or _cfg == null:
		return
	_player_light = host.get_node_or_null("PlayerGlow") as PointLight2D
	if _player_light == null:
		_player_light = PointLight2D.new()
		_player_light.name = "PlayerGlow"
		_player_light.texture = _soft_light_tex()
		_player_light.color = Color(0.85, 0.9, 1.0, 1.0)
		_player_light.energy = _cfg.player_light_energy
		_player_light.texture_scale = maxf(0.2, _cfg.player_light_radius / 64.0)
		_player_light.shadow_enabled = false
		host.add_child(_player_light)


func _physics_process(_delta: float) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var amp := _cfg.flicker_amp if _cfg != null else 0.08
	for entry: Dictionary in _torch_bases:
		var light: PointLight2D = entry.get("light") as PointLight2D
		if light == null or not is_instance_valid(light):
			continue
		var base := float(entry.get("base", 0.8))
		## 时间相位闪烁，固定种子感；不碰 Run RNG。
		var wobble := sin(t * 7.3 + light.position.x * 0.01) * amp + sin(t * 13.1) * amp * 0.5
		light.energy = maxf(0.05, base + wobble)
	if _player_light != null and is_instance_valid(_player_light):
		var player := get_tree().get_first_node_in_group("run_player") as Node2D
		if player != null and is_instance_valid(player):
			_player_light.global_position = player.global_position
			_player_light.visible = true
			## 弱呼吸。
			_player_light.energy = (_cfg.player_light_energy if _cfg else 0.35) * (0.92 + 0.08 * sin(t * 2.1))
		else:
			_player_light.visible = false
	if _fog != null and is_instance_valid(_fog) and not _phase2_applied:
		_fog.modulate.a = _fog_base_a * (0.92 + 0.08 * sin(t * 0.7))
	_check_boss_phase2()


func _check_boss_phase2() -> void:
	if _phase2_applied or theme_id != "room_boss":
		return
	var boss := get_parent().get_node_or_null("Boss") if get_parent() else null
	if boss == null or not (boss is BossController):
		return
	if not (boss as BossController).phase2:
		return
	_phase2_applied = true
	var theme: Dictionary = preload("res://scripts/rooms/room_theme.gd").for_id("room_boss")
	if _modulate != null and theme.has("phase2_modulate"):
		_modulate.color = theme["phase2_modulate"] as Color
	if _fog != null:
		_fog.modulate = Color(0.55, 0.7, 1.0, 0.35)
	var host := get_parent().get_node_or_null("Lighting") if get_parent() else null
	if host != null:
		for child in host.get_children():
			if child is PointLight2D:
				var pl := child as PointLight2D
				pl.color = Color(0.55, 0.75, 1.0, 1.0)
				pl.energy = minf(pl.energy * 1.15, 1.4)


static func _soft_light_tex() -> Texture2D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(31.5, 31.5)
	for y in 64:
		for x in 64:
			var d := Vector2(float(x), float(y)).distance_to(center) / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			image.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(image)
