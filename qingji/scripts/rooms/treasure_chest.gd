extends Area2D

## 宝箱：靠近 + interact 开箱。占位给 1 遗物（levels.tres 可切徽记）。

var opened: bool = false
var _prompt: Label
var _sprite: Sprite2D
var _player_near: bool = false


func _ready() -> void:
	collision_layer = 1 << 10 ## interactable
	collision_mask = 1 << 1 ## player
	monitoring = true
	monitorable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 28.0
	shape.shape = circle
	add_child(shape)
	_sprite = Sprite2D.new()
	## 区感宝箱：青棘残垣绿铜 / 寒霜冰窖冰蓝（setting_palette）。
	var Palette = preload("res://scripts/art/setting_palette.gd")
	var chest_path := Palette.chest_texture_path()
	_sprite.texture = load(chest_path) as Texture2D
	if _sprite.texture == null:
		_sprite.texture = load("res://assets/art/props/chest.png") as Texture2D
	if _sprite.texture == null:
		_sprite.texture = load("res://assets/art/decor/crate.png") as Texture2D
	_sprite.modulate = Palette.chest_modulate()
	var tw := float(_sprite.texture.get_width()) if _sprite.texture != null else 16.0
	var target_w := 48.0
	var s := target_w / maxf(tw, 1.0)
	_sprite.scale = Vector2(s, s)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.z_index = 1
	add_child(_sprite)
	_prompt = Label.new()
	_prompt.text = "F 开箱"
	_prompt.position = Vector2(-28, -52)
	_prompt.visible = false
	_prompt.add_theme_font_size_override("font_size", 12)
	add_child(_prompt)
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)


func _physics_process(_delta: float) -> void:
	if opened or not Run.active:
		return
	if _player_near and Input.is_action_just_pressed("interact"):
		_open()


func _on_enter(body: Node) -> void:
	if body.is_in_group("run_player") or body.is_in_group("player"):
		_player_near = true
		_prompt.visible = not opened


func _on_exit(body: Node) -> void:
	if body.is_in_group("run_player") or body.is_in_group("player"):
		_player_near = false
		_prompt.visible = false


func _open() -> void:
	if opened:
		return
	opened = true
	_prompt.visible = false
	## 开箱高亮：仍保留区感底色上的暖金闪。
	_sprite.modulate = _sprite.modulate.lightened(0.25) * Color(1.15, 1.05, 0.7, 1.0)
	preload("res://scripts/audio/audio_manager.gd").cue("pickup")
	var cam := get_tree().get_first_node_in_group("room_camera")
	if cam != null and cam.has_method("shake"):
		cam.call("shake", 0.2)
	var cfg := preload("res://scripts/rooms/room_content.gd").config()
	if cfg.treasure_give_relic:
		var rng: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("treasure")
		var relic_id := _pick_relic(rng)
		if relic_id != "":
			Run.add_relic(relic_id)
	else:
		Run.add_sigils(cfg.treasure_sigil_amount)
	## 阶段1/2：宝箱可发现氏族信件（content RNG，不耗玩法主 RNG）。
	var Catalog = preload("res://scripts/story/letter_catalog.gd")
	var rng_letter: RandomNumberGenerator = preload("res://scripts/rooms/room_content.gd").content_rng("letter")
	Catalog.try_discover_from_chest(rng_letter)
	var parent := get_parent()
	if parent != null and parent.has_method("set_content_pending"):
		parent.call("set_content_pending", false)
	if Run.has_method("complete_content_room"):
		Run.complete_content_room()


func _pick_relic(rng: RandomNumberGenerator) -> String:
	if Run.has_method("pick_relic_id"):
		return str(Run.call("pick_relic_id", rng))
	return "relic_greed"
