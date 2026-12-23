extends RefCounted

## 每个 effect_id 独占色 + 贴图脉冲。资源预载一次。

const FX := {
	"frost_on_hit": {"color": Color(0.55, 0.85, 1.0), "tex": "res://assets/art/fx/boon/frost_flake.png", "label": "霜"},
	"heavy_vuln": {"color": Color(0.45, 0.75, 1.0), "tex": "res://assets/art/fx/boon/frost_burst.png", "label": "易伤"},
	"skill_frost_burst": {"color": Color(0.5, 0.9, 1.0), "tex": "res://assets/art/fx/boon/frost_burst.png", "label": "霜爆"},
	"ice_self_buff": {"color": Color(0.7, 0.95, 1.0), "tex": "res://assets/art/fx/boon/frost_flake.png", "label": "冰佑"},
	"elite_bonus": {"color": Color(0.4, 0.7, 1.0), "tex": "res://assets/art/fx/boon/frost_burst.png", "label": "精英"},
	"hit_flat_combo3": {"color": Color(0.55, 0.95, 0.4), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "连刺"},
	"dash_spike": {"color": Color(0.7, 0.95, 0.35), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "刺轨"},
	"on_kill_heal": {"color": Color(0.45, 0.95, 0.55), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "汲"},
	"reflect_bonus": {"color": Color(0.6, 0.9, 0.35), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "反刺"},
	"limit_ring": {"color": Color(0.5, 0.85, 0.3), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "刺环"},
	"heavy_size": {"color": Color(0.85, 0.7, 0.4), "tex": "res://assets/art/fx/boon/stone_burst.png", "label": "巨"},
	"charge_accel": {"color": Color(0.9, 0.75, 0.45), "tex": "res://assets/art/fx/boon/stone_burst.png", "label": "迅蓄"},
	"incoming_reduc": {"color": Color(0.75, 0.7, 0.55), "tex": "res://assets/art/fx/boon/stone_burst.png", "label": "岩御"},
	"dash_armor": {"color": Color(0.8, 0.75, 0.6), "tex": "res://assets/art/fx/boon/stone_burst.png", "label": "霸"},
	"limit_quake": {"color": Color(0.9, 0.65, 0.35), "tex": "res://assets/art/fx/boon/stone_burst.png", "label": "震"},
	"dash_recharge": {"color": Color(1.0, 0.75, 0.35), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "迅充"},
	"crit_bonus": {"color": Color(1.0, 0.85, 0.3), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "暴"},
	"skill_dmg": {"color": Color(1.0, 0.7, 0.35), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "野"},
	"move_speed": {"color": Color(1.0, 0.8, 0.45), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "疾"},
	"blink_damage": {"color": Color(0.75, 0.55, 1.0), "tex": "res://assets/art/fx/boon/spirit_blue.png", "label": "影伤"},
}

const RELIC_FX := {
	"relic_ember": {"color": Color(1.0, 0.45, 0.2), "tex": "res://assets/art/fx/boon/ember_flame.png", "label": "烬"},
	"relic_echo": {"color": Color(0.85, 0.65, 1.0), "tex": "res://assets/art/fx/boon/spirit_blue.png", "label": "回响"},
	"relic_leech": {"color": Color(0.9, 0.35, 0.45), "tex": "res://assets/art/fx/boon/ember_flame.png", "label": "吮"},
	"relic_thorns": {"color": Color(0.55, 0.9, 0.4), "tex": "res://assets/art/fx/boon/thorn_burst.png", "label": "荆"},
	"relic_plume": {"color": Color(0.7, 0.85, 1.0), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "羽"},
	"relic_rage": {"color": Color(1.0, 0.35, 0.25), "tex": "res://assets/art/fx/boon/ember_flame.png", "label": "怒"},
	"relic_eye": {"color": Color(1.0, 0.9, 0.4), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "瞳"},
	"relic_greed": {"color": Color(1.0, 0.85, 0.3), "tex": "res://assets/art/fx/boon/wild_ring.png", "label": "欲"},
}

static var _tex_cache: Dictionary = {}


static func play_effect(effect_id: String, at: Vector2, override_label: String = "") -> void:
	var info: Dictionary = FX.get(effect_id, {})
	if info.is_empty():
		HitFeel.proc_pulse(at, Color(0.9, 0.9, 1.0), override_label if override_label != "" else effect_id)
		return
	_burst(at, info, override_label)


static func play_relic(relic_id: String, at: Vector2) -> void:
	var info: Dictionary = RELIC_FX.get(relic_id, {"color": Color(1.0, 0.85, 0.4), "tex": "", "label": relic_id})
	_burst(at, info, "")


static func _burst(at: Vector2, info: Dictionary, override_label: String) -> void:
	var color: Color = info.get("color", Color.WHITE)
	var label := override_label if override_label != "" else str(info.get("label", ""))
	HitFeel.proc_pulse(at, color, label)
	var path := str(info.get("tex", ""))
	if path == "" or not ResourceLoader.exists(path):
		return
	var host := HitFeel.fx_host()
	if host == null:
		return
	var tex: Texture2D = _tex_cache.get(path) as Texture2D
	if tex == null:
		tex = load(path) as Texture2D
		_tex_cache[path] = tex
	if tex == null:
		return
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = true
	spr.global_position = at
	spr.modulate = Color(color.r, color.g, color.b, 0.95)
	spr.z_index = 30
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	## 取条带第一格作图标脉冲（占位）。
	var fw := mini(32, tex.get_width())
	var region := AtlasTexture.new()
	region.atlas = tex
	region.region = Rect2(0, 0, fw, tex.get_height())
	spr.texture = region
	spr.scale = Vector2(1.6, 1.6)
	host.add_child(spr)
	var tw := spr.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "scale", Vector2(2.4, 2.4), 0.28)
	tw.tween_property(spr, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(spr.queue_free)
