extends State

## 冲刺攻击（doc/21 §5.1）：翻滚无敌窗或结束后 8 帧缓冲内轻击 → 1 段冲刺斩。

enum Phase { STARTUP, ACTIVE, RECOVERY }

const LUNGE_PX := 24.0

var phase: Phase = Phase.STARTUP
var frames_left: int = 0
var attack: AttackDef
var _lunged: bool = false


func enter() -> void:
	var body := player()
	preload("res://scripts/audio/audio_manager.gd").cue("dash_strike")
	body.attack_combo_index = 100
	_lunged = false
	attack = load("res://data/attacks/dash_strike.tres") as AttackDef
	if attack == null and body.weapon != null:
		attack = body.weapon.light_at(0)
	_hitbox().begin_swing(attack)
	_set_phase(Phase.STARTUP, attack.startup if attack != null else 2)
	HitFeel.combo_mark(body, 2)
	## 冲刺斩刀光 + 烟尘
	var spr := body.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if spr != null and spr.has_method("_force_swing"):
		spr.call("_force_swing", 100)
	_spawn_dash_smoke(body)


func exit() -> void:
	_hitbox().set_window_active(false)
	var body := player()
	if body != null:
		body.attack_combo_index = 0


func physics_update(_delta: float) -> void:
	if Hitstop.tick():
		return
	var body := player()
	if phase == Phase.STARTUP:
		_hitbox().place()
	if phase == Phase.ACTIVE:
		_hitbox().poll_hits()
	frames_left -= 1
	if frames_left > 0:
		return
	match phase:
		Phase.STARTUP:
			_apply_lunge()
			_set_phase(Phase.ACTIVE, attack.active if attack != null else 4)
		Phase.ACTIVE:
			_set_phase(Phase.RECOVERY, attack.recovery if attack != null else 6)
		Phase.RECOVERY:
			machine.transition(&"Idle", false)


func _apply_lunge() -> void:
	if _lunged:
		return
	_lunged = true
	var body := player()
	var dir: Vector2 = body.facing
	if dir.length_squared() < 0.0001:
		dir = body.dash_direction
	if dir.length_squared() < 0.0001:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	body.velocity = dir * (LUNGE_PX * 60.0)
	body.move_and_slide()
	body.velocity = Vector2.ZERO


func _set_phase(next: Phase, frames: int) -> void:
	phase = next
	frames_left = maxi(1, frames)
	_hitbox().set_window_active(next == Phase.ACTIVE)
	_hitbox().place()


func _hitbox() -> Area2D:
	return player().get_node("HitboxWeapon")


func _spawn_dash_smoke(body: PlayerController) -> void:
	var host := HitFeel.fx_host()
	if host == null or body == null:
		return
	var path := "res://assets/art/fx/dash_smoke_sheet.png"
	if not ResourceLoader.exists(path):
		HitFeel.spawn_sparks(body.global_position, false)
		return
	var tex := load(path) as Texture2D
	if tex == null:
		return
	var spr := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(0, 0, mini(32, tex.get_width()), tex.get_height())
	spr.texture = atlas
	spr.centered = true
	spr.global_position = body.global_position
	spr.modulate = Color(0.85, 0.9, 1.0, 0.85)
	spr.z_index = 5
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(spr)
	var tw := spr.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "global_position", body.global_position - body.facing * 18.0, 0.25)
	tw.tween_property(spr, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(spr.queue_free)
