class_name HazardFallingBrick
extends Node2D

## 坠砖：玩家踩踏板 → 预警 0.4s → 砸落。hazard→player_hurtbox。

const WARN_FRAMES := 24 ## 0.4s
const DAMAGE := 16.0 ## 占位

var _armed: bool = true
var _phase: String = "idle"
var _left: int = 0
var _plate: Area2D
var _hitbox: Area2D
var _warn: Node2D
var _marker: Sprite2D


func _ready() -> void:
	add_to_group("hazards")
	_warn = (load("res://scripts/combat/attack_warn.gd") as GDScript).new() as Node2D
	_warn.name = "AttackWarn"
	add_child(_warn)
	_marker = Sprite2D.new()
	_marker.name = "Brick"
	_marker.texture = load("res://assets/art/decor/crate.png") as Texture2D
	_marker.centered = true
	_marker.scale = Vector2(1.6, 1.0)
	_marker.modulate = Color(0.65, 0.55, 0.45, 0.85)
	_marker.position = Vector2(0, -48)
	_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_marker)
	var plate_spr := Sprite2D.new()
	plate_spr.name = "Plate"
	plate_spr.texture = load("res://assets/art/decor/skull.png") as Texture2D
	plate_spr.centered = true
	plate_spr.scale = Vector2(1.5, 0.8)
	plate_spr.modulate = Color(0.7, 0.7, 0.75, 0.7)
	plate_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(plate_spr)
	_plate = Area2D.new()
	_plate.name = "PlateArea"
	_plate.collision_layer = 0
	_plate.collision_mask = 8 ## 检测玩家 hurtbox
	_plate.monitoring = true
	_plate.monitorable = false
	var pshape := CollisionShape2D.new()
	var prect := RectangleShape2D.new()
	prect.size = Vector2(28, 16)
	pshape.shape = prect
	_plate.add_child(pshape)
	add_child(_plate)
	_plate.area_entered.connect(_on_plate)
	_hitbox = Area2D.new()
	_hitbox.name = "Impact"
	_hitbox.collision_layer = 512
	_hitbox.collision_mask = 8
	_hitbox.monitoring = false
	_hitbox.monitorable = false
	var hshape := CollisionShape2D.new()
	var hcircle := CircleShape2D.new()
	hcircle.radius = 28.0
	hshape.shape = hcircle
	_hitbox.add_child(hshape)
	add_child(_hitbox)
	_hitbox.area_entered.connect(_on_impact)


func _physics_process(_delta: float) -> void:
	if _phase == "warn":
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.05)
		_warn.call("show_ground_ring", 28.0, Color(0.9, 0.55, 0.2, 1.0), pulse)
		_marker.modulate.a = 0.5 + 0.5 * pulse
		_left -= 1
		if _left <= 0:
			_phase = "fall"
			_left = 8
			_hitbox.monitoring = true
			_marker.position = Vector2.ZERO
			_marker.modulate = Color(0.55, 0.45, 0.35, 1.0)
			var cam := get_tree().get_first_node_in_group("room_camera")
			if cam != null and cam.has_method("shake"):
				cam.call("shake", 0.2)
	elif _phase == "fall":
		_left -= 1
		if _left <= 0:
			_hitbox.monitoring = false
			_warn.call("clear_all")
			_phase = "spent"
			_armed = false


func _on_plate(area: Area2D) -> void:
	if not _armed or _phase != "idle":
		return
	var body := area.get_parent()
	if body == null:
		return
	if not (body.is_in_group("player") or body.is_in_group("run_player")):
		return
	_phase = "warn"
	_left = WARN_FRAMES
	preload("res://scripts/audio/audio_manager.gd").cue("warn")


func _on_impact(area: Area2D) -> void:
	if _phase != "fall":
		return
	var target := area.get_parent()
	if target == null or not target.has_method("receive_hit"):
		return
	if not (target.is_in_group("player") or target.is_in_group("run_player")):
		return
	target.call("receive_hit", DAMAGE, 30.0, Vector2.DOWN)
