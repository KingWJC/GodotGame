extends RefCounted

## 轻击三段 / 重击 / 冲刺斩刀光图集（Ninja Slash CC0）。运行时切条，不每帧 load。

const PATHS := {
	0: "res://assets/art/fx/slash_01.png",
	1: "res://assets/art/fx/slash_02.png",
	2: "res://assets/art/fx/slash_03.png",
	99: "res://assets/art/fx/slash_arc.png",
	100: "res://assets/art/fx/slash_multi.png", ## 冲刺斩
}

static var _cache: Dictionary = {}


static func frames_for_combo(combo_index: int) -> SpriteFrames:
	var key := combo_index
	if key != 99 and key != 100:
		key = clampi(combo_index, 0, 2)
	if _cache.has(key):
		return _cache[key] as SpriteFrames
	var path := str(PATHS.get(key, PATHS[0]))
	if not ResourceLoader.exists(path):
		path = "res://assets/art/fx/slash_curved.png"
	var frames := _strip_to_frames(path, 4)
	_cache[key] = frames
	return frames


static func _strip_to_frames(path: String, want: int) -> SpriteFrames:
	var tex := load(path) as Texture2D
	var sf := SpriteFrames.new()
	sf.add_animation("play")
	sf.set_animation_loop("play", false)
	sf.set_animation_speed("play", 18.0)
	if tex == null:
		return sf
	var w := tex.get_width()
	var h := tex.get_height()
	var n := maxi(1, mini(want, w / maxi(1, h)))
	## 近似等分横条；末帧吃掉余数。
	var cell := int(w / n)
	for i in n:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		var x := i * cell
		var ww := cell if i < n - 1 else (w - x)
		atlas.region = Rect2(x, 0, ww, h)
		sf.add_frame("play", atlas, 1.0)
	return sf
