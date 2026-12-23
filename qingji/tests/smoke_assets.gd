extends Node

const FRAME_PATHS: Array[String] = [
	"res://assets/art/player/player_frames.tres",
	"res://assets/art/enemies/bandit_frames.tres",
	"res://assets/art/enemies/archer_frames.tres",
	"res://assets/art/enemies/shield_frames.tres",
	"res://assets/art/enemies/lancer_frames.tres",
	"res://assets/art/enemies/boss_frames.tres",
	"res://assets/art/enemies/servant_frames.tres",
]

const ANIMS: Array[String] = ["idle_down", "idle_up", "idle_left", "idle_right", "walk_down", "attack_down", "dead", "dash"]

var _failed := false


func _ready() -> void:
	_run()


func _run() -> void:
	for path: String in FRAME_PATHS:
		var frames := load(path) as SpriteFrames
		if frames == null:
			_fail("missing frames %s" % path)
			continue
		for anim: String in ANIMS:
			if not frames.has_animation(anim):
				_fail("%s missing %s" % [path, anim])
	if _failed:
		_finish()
		return

	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	add_child(player)
	var enemy := (load("res://scenes/enemies/enemy.tscn") as PackedScene).instantiate() as EnemyController
	enemy.definition = load("res://data/enemies/bandit.tres") as EnemyDef
	enemy.ai_enabled = false
	enemy.position = Vector2(80, 40)
	add_child(enemy)
	var boss := (load("res://scenes/enemies/boss.tscn") as PackedScene).instantiate() as BossController
	boss.ai_enabled = false
	boss.position = Vector2(160, 40)
	add_child(boss)

	await get_tree().process_frame
	_assert_sprite(player, "player")
	_assert_sprite(enemy, "enemy")
	_assert_sprite(boss, "boss")
	var boss_sprite := boss.get_node("Sprite2D") as AnimatedSprite2D
	if boss_sprite != null and not is_equal_approx(boss_sprite.scale.x, 2.5):
		_fail("boss scale %.2f" % boss_sprite.scale.x)
	for _i: int in 300:
		await get_tree().physics_frame
	_finish()


func _assert_sprite(node: Node, label: String) -> void:
	var sprite := node.get_node_or_null("Sprite2D") as AnimatedSprite2D
	if sprite == null or sprite.sprite_frames == null:
		_fail("%s sprite_frames is null" % label)


func _fail(message: String) -> void:
	_failed = true
	print("FAIL: %s" % message)


func _finish() -> void:
	if _failed:
		get_tree().quit(1)
		return
	print("SMOKE ASSETS PASS")
	get_tree().quit(0)
