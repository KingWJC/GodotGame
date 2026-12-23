extends Node

## 挂在 Game/AudioManager。Music/SFX 总线；无头静音；BGM 淡入淡出 0.2s。

const FADE_SEC := 0.2

const SFX := {
	"hit": "res://assets/audio/sfx/hit.wav",
	"slash": "res://assets/audio/sfx/slash.wav",
	"dash": "res://assets/audio/sfx/dash.wav",
	"death": "res://assets/audio/sfx/death.wav",
	"pickup": "res://assets/audio/sfx/pickup.wav",
	"skill_thrust": "res://assets/audio/sfx/enemy_hit.wav",
	"skill_whirl": "res://assets/audio/sfx/slash.wav",
	"skill_guard": "res://assets/audio/sfx/ui_accept.wav",
	"skill_shot": "res://assets/audio/sfx/warn.wav",
	"skill_roar": "res://assets/audio/sfx/boss_hit.wav",
	"skill_blink": "res://assets/audio/sfx/dash.wav",
	"limit_sword": "res://assets/audio/sfx/slash.wav",
	"limit_dagger": "res://assets/audio/sfx/hit.wav",
	"limit_spear": "res://assets/audio/sfx/enemy_hit.wav",
	"limit_axe": "res://assets/audio/sfx/death.wav",
	"dash_strike": "res://assets/audio/sfx/enemy_hit.wav",
	## H9 层次：UI / 预警 / 祝福 / Boss·敌人受击
	"ui_accept": "res://assets/audio/sfx/ui_accept.wav",
	"ui_cancel": "res://assets/audio/sfx/ui_cancel.wav",
	"ui_hover": "res://assets/audio/sfx/ui_hover.wav",
	"warn": "res://assets/audio/sfx/warn.wav",
	"boon": "res://assets/audio/sfx/boon.wav",
	"boss_hit": "res://assets/audio/sfx/boss_hit.wav",
	"enemy_hit": "res://assets/audio/sfx/enemy_hit.wav",
}

## 场景 → BGM 路径（与 assets/audio/bgm/BGM_MANIFEST.md 同步）
const BGM := {
	"hub": "res://assets/audio/bgm/hub.ogg",
	"r1_combat": "res://assets/audio/bgm/temple.ogg",
	"r1_elite": "res://assets/audio/bgm/dark_castle.ogg",
	"r1_boss": "res://assets/audio/bgm/tension.ogg",
	"r1_shop": "res://assets/audio/bgm/ruins.ogg",
	"r2_combat": "res://assets/audio/bgm/crypt.ogg",
	"r2_elite": "res://assets/audio/bgm/crypt.ogg",
	"r2_boss": "res://assets/audio/bgm/final_area.ogg",
	"r2_shop": "res://assets/audio/bgm/lament.ogg",
	"fallback": "res://assets/audio/bgm/fight.ogg",
}

var _players: Array[AudioStreamPlayer] = []
var _bgm: AudioStreamPlayer
var _streams: Dictionary = {}
var _pitch_cursor: int = 0
var _bgm_path: String = ""
var _fade_tween: Tween


static func cue(id: String) -> void:
	var node := _manager()
	if node != null:
		node.play_sfx(id)


static func cue_bgm(path: String) -> void:
	var node := _manager()
	if node != null:
		node.play_bgm(path)


static func cue_bgm_key(key: String) -> void:
	var path := str(BGM.get(key, BGM["fallback"]))
	cue_bgm(path)


static func _manager() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return null
	var node := (loop as SceneTree).root.get_node_or_null("Game/AudioManager")
	if node != null and node.has_method("play_sfx"):
		return node
	return null


func _ready() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.name = "Bgm"
	_bgm.bus = "Music"
	add_child(_bgm)
	for _i: int in 6:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_players.append(player)
	_preload_streams()


func _preload_streams() -> void:
	for id: String in SFX:
		var stream := load(str(SFX[id])) as AudioStream
		if stream != null:
			_streams[id] = stream


func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _bgm != null:
		_bgm.stop()
		_bgm.stream = null
	for player: AudioStreamPlayer in _players:
		player.stop()
		player.stream = null


func play_sfx(id: String) -> void:
	if _headless() or not _streams.has(id) or _players.is_empty():
		return
	var stream: AudioStream = _streams[id]
	var feel := HitFeel.config()
	var jitter := feel.sfx_pitch_jitter
	## 固定相位表，不用玩法 RNG。
	var table: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
	var pitch := 1.0 + table[_pitch_cursor % table.size()] * jitter
	_pitch_cursor = (_pitch_cursor + 1) % table.size()
	for player: AudioStreamPlayer in _players:
		if not player.playing:
			player.stream = stream
			player.pitch_scale = pitch
			player.play()
			return
	_players[0].stream = stream
	_players[0].pitch_scale = pitch
	_players[0].play()


func play_bgm(path: String) -> void:
	if _headless() or _bgm == null:
		return
	if path == _bgm_path and _bgm.playing:
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_bgm_path = path
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if not _bgm.playing or _bgm.stream == null:
		_bgm.stream = stream
		_bgm.volume_db = -40.0
		_bgm.play()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_bgm, "volume_db", 0.0, FADE_SEC)
		return
	## 淡出 → 换曲 → 淡入（0.2s + 0.2s）
	_fade_tween = create_tween()
	_fade_tween.tween_property(_bgm, "volume_db", -40.0, FADE_SEC)
	_fade_tween.tween_callback(func() -> void:
		_bgm.stream = stream
		_bgm.volume_db = -40.0
		_bgm.play()
	)
	_fade_tween.tween_property(_bgm, "volume_db", 0.0, FADE_SEC)


func _headless() -> bool:
	return DisplayServer.get_name() == "headless"
