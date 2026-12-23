extends Node

## 切房间只替换 RoomHost 的子节点。
## 淡入淡出 0.2s = 12 帧 @60。

signal room_loaded
signal reward_resolved

const REWARD_TIMEOUT_FRAMES := 600
const RELIC_STACK_CAP := 3
const RESOLVE_CAP := 100

const FADE_FRAMES := 12
const COMBAT_SCENES: Array[String] = [
	"res://scenes/rooms/room_arena.tscn",
	"res://scenes/rooms/room_pillars.tscn",
	"res://scenes/rooms/room_corridor.tscn",
]
const ELITE_SCENE := "res://scenes/rooms/room_elite.tscn"
const TREASURE_SCENE := "res://scenes/rooms/room_treasure.tscn"
const SHOP_SCENE := "res://scenes/rooms/room_shop.tscn"
const EVENT_SCENE := "res://scenes/rooms/room_fountain.tscn"
const BOSS_SCENE := "res://scenes/rooms/room_boss.tscn"

var seed: int = 0
var floor: int = 0
## 兼容旧字段：H4 起不再表示 7 层选项表；保留为空或调试用。
var map: Array = []
var current_room: Dictionary = {}
var run_stats: Dictionary = {}
var active: bool = false
var auto_reward: bool = false
## 兼容：>0 时 run_root 跳转到对应深度；>=7 或指定 boss 进 Boss 房。
var debug_start_floor: int = 0
## 调试 Boss 搭配：不写 Meta 存档。permanents 键为 hp/damage/dash。
var debug_loadout: Dictionary = {}
var debug_permanents: Dictionary = {}
var result_victory: bool = false
var skip_result_departure: bool = false
var vigor: int = 0
var might: int = 0
var agility: int = 0
var sigils: int = 0
var resolve: int = 0
## H8：纪念品/信物开局修正（局内态，结算清空装备）。
var _meta_start_applied: bool = false
var _keepsake_first_clear_mult: float = 1.0
var _sigil_gain_bonus: float = 0.0
var dash_charge_bonus: int = 0 ## 信物 meta_dash_charge 占位
var pity: int = 0
var reward_open: bool = false
var reward_timeout_frames: int = REWARD_TIMEOUT_FRAMES
var reward_cards: Array = []
var skill_slots: Array = [null, null]
var skill_cd_frames: Array[int] = [0, 0]
var guard_frames: int = 0
var roar_frames: int = 0

## H4 区域图状态（doc/21 §3）。
var region_index: int = 1
var region_graph: Dictionary = {}
var room_node_id: String = ""
var rooms_visited: int = 0

var _reward_armed: bool = false
var _sigils_banked: int = 0
var _reward_frames: int = 0
var _reward_ui: RewardPicker = null
var _result_ui: ResultScreen = null
var _reward_rng := RandomNumberGenerator.new()
var _sigil_rng := RandomNumberGenerator.new()
## 战斗掷骰（暴击等）。seed = Run.seed + 固定偏移，不消耗奖励/地图 RNG。
var _combat_rng := RandomNumberGenerator.new()
const COMBAT_RNG_OFFSET := 10007
const REWARD_RNG_OFFSET := 17
const CONTENT_RNG_OFFSET := 23
const SIGIL_RNG_OFFSET := 7
const BOON_RNG_OFFSET := 409
var _map_rng := RandomNumberGenerator.new()
var _content_rng := RandomNumberGenerator.new()
var _boon_rng := RandomNumberGenerator.new()
var _skill_catalog: Dictionary = {}
var _relic_catalog: Dictionary = {}
var _boon_catalog: Dictionary = {}
var _patron_catalog: Dictionary = {}
var _held_relics: Dictionary = {}
var _relic_stacks: Dictionary = {}
## H7：槽位 → 祝福实例 {id,level,rarity,slot,effect_id,param_a,param_b,display_name,patron_id,max_level,short_effect}
var _slot_boons: Dictionary = {}
var boon_pity: int = 0
const BOON_LEVEL_CAP := 3
const BOON_MAX_CONVERT_SIGILS := 15
var rage_pulse_frames: int = 0
var greed_flash_frames: int = 0

var _busy: bool = false
var _room_token: int = 0
var _live_enemies: Array[Node] = []
var _cleared: bool = false
var route_taken: Array[String] = []
var route_open: bool = false
var _route_ui: RoutePicker = null
var _result_delay_frames: int = 0
var _result_pending_victory: bool = false
var _result_pending: bool = false
var _reward_delay_frames: int = 0
## H6：区 Boss 死后延迟进下一区（不丢 Build）。
var _region_advance_pending: bool = false
var _region_advance_frames: int = 0
var _region_advance_target: int = 0
var _region_boss_handled: bool = false
const REGION_MAP_OFFSET := 7919
var _reward_pending: bool = false
var _entry_from_id: String = ""
var _RegionGraphBuilder = preload("res://scripts/run/region_graph_builder.gd")
var _RegionDefScript = preload("res://scripts/run/region_def.gd")


func _ready() -> void:
	if not Events.enemy_died.is_connected(_on_enemy_died):
		Events.enemy_died.connect(_on_enemy_died)


func start_run(new_seed: int) -> void:
	end_run()
	seed = new_seed
	active = true
	floor = 1
	region_index = 1
	room_node_id = ""
	rooms_visited = 0
	_entry_from_id = ""
	_region_boss_handled = false
	_region_advance_pending = false
	_map_rng.seed = seed
	region_graph = _generate_region_graph(region_index)
	map = _legacy_map_shadow()
	current_room = {}
	run_stats = {"rooms_cleared": 0, "rooms_entered": 0, "kills": 0}
	_reset_build()
	_reward_rng.seed = seed + REWARD_RNG_OFFSET
	_sigil_rng.seed = seed + SIGIL_RNG_OFFSET
	_combat_rng.seed = seed + COMBAT_RNG_OFFSET
	_content_rng.seed = seed + CONTENT_RNG_OFFSET
	_boon_rng.seed = seed + BOON_RNG_OFFSET
	route_taken.clear()
	_close_route()
	_meta_start_applied = false
	_keepsake_first_clear_mult = 1.0
	_sigil_gain_bonus = 0.0
	dash_charge_bonus = 0


## 暂停「放弃本局」：徽记入账 + 记败北，再清局（不弹结算屏）。
func abandon_run() -> void:
	_bank_run_sigils()
	Meta.note_run_result(false)
	preload("res://scripts/story/keepsake_catalog.gd").clear_run_equip()
	Meta.save()
	end_run()


func end_run() -> void:
	_room_token += 1
	_live_enemies.clear()
	_cleared = false
	_busy = false
	_free_host_children()
	_set_door(false)
	map = []
	region_graph = {}
	room_node_id = ""
	rooms_visited = 0
	region_index = 1
	_entry_from_id = ""
	current_room = {}
	floor = 0
	seed = 0
	active = false
	auto_reward = false
	run_stats = {"rooms_cleared": 0, "rooms_entered": 0, "kills": 0}
	route_taken.clear()
	_result_pending = false
	_result_delay_frames = 0
	_region_advance_pending = false
	_region_advance_frames = 0
	_region_advance_target = 0
	_region_boss_handled = false
	_close_reward()
	_close_route()
	_reset_build()
	_meta_start_applied = false
	_keepsake_first_clear_mult = 1.0
	_sigil_gain_bonus = 0.0
	dash_charge_bonus = 0
	debug_loadout = {}
	debug_permanents = {}
	debug_start_floor = 0


func has_permanent_for_run(key: String) -> bool:
	return Meta.has_permanent(key) or bool(debug_permanents.get(key, false))


func map_canonical() -> String:
	return _RegionGraphBuilder.canonical(region_graph)


func map_hash() -> int:
	return _RegionGraphBuilder.hash_of(region_graph)


func content_rng() -> RandomNumberGenerator:
	return _content_rng


func current_door_options() -> Array:
	## 当前房出度边 → RoutePicker / 门 UI 用（含 type/scene/reward_preview/node_id）。
	if region_graph.is_empty() or room_node_id.is_empty():
		return []
	var outs: Array = _RegionGraphBuilder.outs_of(region_graph, room_node_id)
	var options: Array = []
	for to_id in outs:
		var tid := str(to_id)
		options.append({
			"type": _RegionGraphBuilder.node_type(region_graph, tid),
			"scene": _RegionGraphBuilder.node_scene(region_graph, tid),
			"reward_preview": _RegionGraphBuilder.node_preview(region_graph, tid),
			"node_id": tid,
		})
	return options


func enter_room(node_id: String) -> void:
	if region_graph.is_empty() or node_id.is_empty():
		return
	var nodes: Dictionary = region_graph.get("nodes", {})
	if not nodes.has(node_id):
		push_error("enter_room unknown node %s" % node_id)
		return
	_close_route()
	_entry_from_id = room_node_id
	room_node_id = node_id
	rooms_visited += 1
	floor = rooms_visited
	var node: Dictionary = (nodes[node_id] as Dictionary).duplicate(true)
	node["floor"] = floor
	node["index"] = 0
	current_room = node
	var room_type := str(node.get("type", ""))
	route_taken.append(room_type)
	_reward_armed = auto_reward and (room_type == "combat" or room_type == "elite")
	await change_room(str(node.get("scene", "")))


func enter_door(door_index: int) -> void:
	var options := current_door_options()
	if options.is_empty():
		return
	var index := clampi(door_index, 0, options.size() - 1)
	var opt: Dictionary = options[index]
	await enter_room(str(opt.get("node_id", "")))


## 兼容旧 API：floor 1=入口；>=7 或 debug Boss=Boss 节点；否则按门索引前进。
func enter_floor(floor_number: int, option_index: int) -> void:
	if region_graph.is_empty():
		return
	if room_node_id.is_empty() or floor_number <= 1:
		await enter_room(str(region_graph.get("entrance_id", "n0")))
		return
	if floor_number >= 7:
		await enter_room(str(region_graph.get("boss_id", "n9")))
		return
	await enter_door(option_index)


func continue_to_next_floor() -> void:
	## 新语义（保留函数名）：沿当前节点出度字典序第 0 条边前进。
	if _busy or not active or room_node_id.is_empty():
		return
	var options := current_door_options()
	if options.is_empty():
		return
	_close_route()
	await enter_door(0)


## 玩家点「继续」：弹出选门；仅一项时直接进入。
func request_next_floor() -> void:
	if _busy or not active or room_node_id.is_empty():
		return
	if route_open or reward_open:
		return
	var options := current_door_options()
	if options.is_empty():
		return
	if options.size() <= 1:
		await enter_door(0)
		return
	_open_route_picker(options)


func change_room(scene_path: String) -> void:
	while _busy:
		await room_loaded
	_busy = true
	_set_door(false)
	await _fade_to(1.0)
	## 必须在 _mount_room 之前读 prior（mount 会改写 current_room.scene）。
	var prior_scene := str(current_room.get("scene", ""))
	var prior_type := str(current_room.get("type", "")).strip_edges()
	_mount_room(scene_path)
	var inferred := _type_from_scene(scene_path)
	## 图节点 type 优先（enter_room 已写入且 scene 一致）；调试直接换场景则按路径推断。
	if prior_type.is_empty() or prior_type == "null" or scene_path != prior_scene:
		current_room["type"] = inferred
	current_room["scene"] = scene_path
	_cue_room_bgm(str(current_room["type"]))
	_place_player()
	await _fade_to(0.0)
	_bind_enemies()
	if active:
		run_stats["rooms_entered"] = int(run_stats["rooms_entered"]) + 1
	_busy = false
	room_loaded.emit()


func _cue_room_bgm(room_type: String) -> void:
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	## H9：区1 Temple/DarkCastle/Tension；区2 Crypt/Lament/FinalArea；淡入淡出见 AudioManager。
	var r2 := int(region_index) >= 2
	var key := "fallback"
	match room_type:
		"boss":
			key = "r2_boss" if r2 else "r1_boss"
		"elite":
			key = "r2_elite" if r2 else "r1_elite"
		"combat":
			key = "r2_combat" if r2 else "r1_combat"
		"shop", "event", "treasure", "fountain":
			key = "r2_shop" if r2 else "r1_shop"
		_:
			key = "r2_combat" if r2 else "r1_combat"
	AudioCue.cue_bgm_key(key)


func wait_until_idle() -> void:
	while _busy:
		await room_loaded


func _generate_region_graph(region: int) -> Dictionary:
	var def := _load_region_def(region)
	var graph: Dictionary = _RegionGraphBuilder.build(def, _map_rng)
	var errors: PackedStringArray = _RegionGraphBuilder.validate(graph)
	if not errors.is_empty():
		push_warning("region graph validate: %s" % ", ".join(errors))
	return graph


func _load_region_def(region: int) -> Resource:
	var path := "res://data/regions/biome_%d.tres" % region
	if ResourceLoader.exists(path):
		var res := load(path)
		if res != null:
			return res
	## 占位：资源缺失时用默认 RegionDef。
	var def = _RegionDefScript.new()
	def.id = "biome_%d" % region
	def.display_name = "青棘残垣" if region == 1 else "寒霜冰窖"
	return def


func _legacy_map_shadow() -> Array:
	## 调试用：把当前区域出度展成伪「层」表，避免旧工具空读崩溃。
	## 正式路径请用 region_graph / current_door_options。
	var shadow: Array = []
	if region_graph.is_empty():
		return shadow
	var ids: Array = region_graph.get("node_ids", [])
	for i in ids.size():
		var id := str(ids[i])
		var outs := current_door_options_from(id)
		if outs.is_empty():
			outs = [{
				"type": _RegionGraphBuilder.node_type(region_graph, id),
				"scene": _RegionGraphBuilder.node_scene(region_graph, id),
				"reward_preview": _RegionGraphBuilder.node_preview(region_graph, id),
				"node_id": id,
			}]
		shadow.append({"floor": i + 1, "options": outs, "node_id": id})
	return shadow


func current_door_options_from(node_id: String) -> Array:
	if region_graph.is_empty() or node_id.is_empty():
		return []
	var outs: Array = _RegionGraphBuilder.outs_of(region_graph, node_id)
	var options: Array = []
	for to_id in outs:
		var tid := str(to_id)
		options.append({
			"type": _RegionGraphBuilder.node_type(region_graph, tid),
			"scene": _RegionGraphBuilder.node_scene(region_graph, tid),
			"reward_preview": _RegionGraphBuilder.node_preview(region_graph, tid),
			"node_id": tid,
		})
	return options


func _mount_room(scene_path: String) -> void:
	var host := _host()
	if host == null:
		return
	_room_token += 1
	_live_enemies.clear()
	_cleared = false
	_free_host_children()
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("Missing room scene: %s" % scene_path)
		return
	var room := packed.instantiate()
	host.add_child(room)
	current_room["scene"] = scene_path


func _type_from_scene(scene_path: String) -> String:
	## 用文件名后缀识别，兼容 room_frost_*（contains("room_shop") 匹配不到 frost_shop）。
	var base := scene_path.get_file().get_basename()
	if base.ends_with("_elite") or base.contains("room_elite"):
		return "elite"
	if base.ends_with("_boss") or base.contains("room_boss"):
		return "boss"
	if base.ends_with("_treasure") or base.contains("room_treasure"):
		return "treasure"
	if base.ends_with("_shop") or base.contains("room_shop"):
		return "shop"
	if base.ends_with("_fountain") or base.contains("room_fountain"):
		return "event"
	return "combat"


func _place_player() -> void:
	var host := _host()
	var player := _run_player()
	if host == null or player == null or host.get_child_count() == 0:
		return
	var room := host.get_child(host.get_child_count() - 1)
	var at := _entry_spawn_position(room)
	if at != Vector2.INF:
		player.global_position = at
	else:
		var spawn := _find_spawn(room)
		if spawn != null:
			player.global_position = spawn.global_position
	player.velocity = Vector2.ZERO
	_unstuck_player(player, room)
	_apply_meta_run_start_once()


func _apply_meta_run_start_once() -> void:
	if _meta_start_applied or not active:
		return
	_meta_start_applied = true
	_apply_equipped_weapon()
	_apply_debug_loadout()
	var Catalog = preload("res://scripts/story/keepsake_catalog.gd")
	var def = Catalog.get_def(Meta.keepsake_equipped)
	if def != null and str(def.get("effect_id")) == "first_room_sigil":
		_keepsake_first_clear_mult = maxf(1.0, float(def.get("param_a")))
	Catalog.apply_run_start(self)
	_apply_sigil_cards_start()


func _apply_equipped_weapon() -> void:
	var wid := str(Meta.weapon_equipped)
	if wid.is_empty():
		wid = "sword"
	if wid != "sword" and not Meta.is_unlocked(wid):
		wid = "sword"
	var path := "res://data/weapons/%s.tres" % wid
	if not ResourceLoader.exists(path):
		path = "res://data/weapons/sword.tres"
	var wpn := load(path) as WeaponDef
	var body := bound_player()
	if body != null and wpn != null:
		body.equip_weapon(wpn)


func _apply_debug_loadout() -> void:
	if debug_loadout.is_empty():
		return
	var pack: Dictionary = debug_loadout.duplicate(true)
	debug_loadout = {}
	var wid := str(pack.get("weapon", ""))
	if wid != "":
		var path := "res://data/weapons/%s.tres" % wid
		if ResourceLoader.exists(path):
			var wpn := load(path) as WeaponDef
			var body := bound_player()
			if body != null and wpn != null:
				body.equip_weapon(wpn)
	var skills: Array = pack.get("skills", [])
	for i in skills.size():
		grant_skill(str(skills[i]), i)
	var relics: Array = pack.get("relics", [])
	for relic_id in relics:
		add_relic(str(relic_id))
	var boons: Array = pack.get("boons", [])
	for boon_id in boons:
		add_boon(str(boon_id), "epic")


func _apply_sigil_cards_start() -> void:
	Meta._ensure_sigil_catalog()
	for cid: String in Meta.sigil_cards_equipped:
		var def: Resource = Meta._sigil_catalog.get(cid)
		if def == null:
			continue
		var effect := str(def.get("effect_id"))
		var param := float(def.get("param_a"))
		match effect:
			"meta_might":
				add_stat("might", int(param))
			"meta_vigor":
				add_stat("vigor", int(param))
			"meta_resolve":
				resolve = mini(RESOLVE_CAP, resolve + int(param))
			"meta_sigil_bonus":
				_sigil_gain_bonus += param
			"meta_dash_charge":
				dash_charge_bonus += int(param)
				var body2 := bound_player()
				if body2 != null:
					body2.charges = mini(body2.max_dash_charges(), int(body2.charges) + int(param))
			_:
				pass


func _entry_spawn_position(room: Node) -> Vector2:
	## 按来源方向贴近入口门内侧；多推一些避免卡墙。
	if room == null:
		return Vector2.INF
	if room.has_meta("anchor_doors"):
		var doors: Array = room.get_meta("anchor_doors")
		if not doors.is_empty():
			var door_pos: Vector2 = doors[0]
			var spawn := _find_spawn(room)
			var center := spawn.global_position if spawn != null else door_pos
			var inward := (center - door_pos).normalized()
			if inward.length_squared() < 0.01:
				inward = Vector2.RIGHT
			## 56px≈1.75 格内侧，再略朝出生点靠，减少门框卡死。
			return door_pos + inward * 56.0
	var markers := room.get_node_or_null("DoorMarkers")
	if markers != null and markers.get_child_count() > 0:
		var spr := markers.get_child(0) as Node2D
		if spr != null:
			var spawn2 := _find_spawn(room)
			var center2 := spawn2.global_position if spawn2 != null else spr.global_position
			var inward2 := (center2 - spr.global_position).normalized()
			if inward2.length_squared() < 0.01:
				inward2 = Vector2.RIGHT
			return spr.global_position + inward2 * 56.0
	return Vector2.INF


func _unstuck_player(player: PlayerController, room: Node) -> void:
	if player == null:
		return
	var inward := Vector2.RIGHT
	if room != null and room.has_meta("playable_rect"):
		var rect: Rect2 = room.get_meta("playable_rect")
		var center := rect.get_center()
		var to_center := center - player.global_position
		if to_center.length_squared() > 0.01:
			inward = to_center.normalized()
	## 朝房间中心连推，直到短位移不再撞墙（最多 12 步）。
	for _i in 12:
		if not player.test_move(player.global_transform, inward * 4.0):
			break
		player.global_position += inward * 8.0
	player.velocity = Vector2.ZERO
	if room != null and room.has_meta("playable_rect"):
		var r: Rect2 = room.get_meta("playable_rect")
		player.global_position = player.global_position.clamp(
			r.position + Vector2(10, 10),
			r.position + r.size - Vector2(10, 10)
		)


func _bind_enemies() -> void:
	var host := _host()
	if host == null or host.get_child_count() == 0:
		return
	var room := host.get_child(host.get_child_count() - 1)
	var token := _room_token
	var found: Array[Node] = []
	_collect_enemies(room, found)
	_live_enemies = found
	if found.is_empty():
		## 宝箱/商店/事件：有内容待完成时不因无敌人立刻清房。
		if room.has_method("is_content_pending") and bool(room.call("is_content_pending")):
			return
		_mark_cleared()
		return
	for enemy: Node in found:
		var cb := _on_enemy_left.bind(enemy, token)
		if not enemy.tree_exited.is_connected(cb):
			enemy.tree_exited.connect(cb, CONNECT_ONE_SHOT)


## 波次刷出后由 WaveController 调用，重新挂清房监听。
func register_wave_enemies(enemies: Array) -> void:
	var token := _room_token
	_live_enemies.clear()
	for enemy: Variant in enemies:
		if enemy is Node and is_instance_valid(enemy as Node):
			var node := enemy as Node
			_live_enemies.append(node)
			node.tree_exited.connect(_on_enemy_left.bind(node, token), CONNECT_ONE_SHOT)


func _on_enemy_left(enemy: Node, token: int) -> void:
	if not is_inside_tree() or token != _room_token:
		return
	_live_enemies.erase(enemy)
	_prune_live_enemies()
	if not _live_enemies.is_empty():
		return
	## 防列表失步：房内仍有活怪则重新挂接，绝不提前弹奖励。
	if _rebind_if_room_has_enemies(token):
		return
	var waves := _current_wave_controller()
	if waves != null and waves.has_method("on_wave_cleared"):
		## 还有下一波：间隙中不得清房 / 发奖励 / 开门。
		if bool(waves.call("on_wave_cleared")):
			return
	_mark_cleared()


func _prune_live_enemies() -> void:
	var kept: Array[Node] = []
	for node: Node in _live_enemies:
		if is_instance_valid(node) and node.is_inside_tree():
			kept.append(node)
	_live_enemies = kept


func _rebind_if_room_has_enemies(token: int) -> bool:
	var host := _host()
	if host == null or host.get_child_count() == 0:
		return false
	var room := host.get_child(host.get_child_count() - 1)
	var found: Array[Node] = []
	_collect_enemies(room, found)
	var live: Array[Node] = []
	for node: Node in found:
		if not is_instance_valid(node):
			continue
		## 死亡演出中仍算占场，等 tree_exited。
		if node is EnemyController and (node as EnemyController).state == EnemyController.StateKind.DIE:
			live.append(node)
		elif node is EnemyController:
			live.append(node)
		else:
			live.append(node)
	if live.is_empty():
		return false
	_live_enemies = live
	for node: Node in live:
		## CONNECT_ONE_SHOT：可能已连过，重复 connect 安全性依赖 Godot；用 callable 去重。
		var cb := _on_enemy_left.bind(node, token)
		if not node.tree_exited.is_connected(cb):
			node.tree_exited.connect(cb, CONNECT_ONE_SHOT)
	return true


func _mark_cleared() -> void:
	if _cleared or not active:
		return
	if _result_ui != null and is_instance_valid(_result_ui):
		return
	var waves := _current_wave_controller()
	if waves != null and waves.has_method("has_pending_waves") and bool(waves.call("has_pending_waves")):
		return
	if waves != null and waves.has_method("is_between_waves") and bool(waves.call("is_between_waves")):
		return
	## 再扫一次：有活怪/死亡演出则不开门、不发奖励。
	if _rebind_if_room_has_enemies(_room_token):
		return
	_cleared = true
	run_stats["rooms_cleared"] = int(run_stats["rooms_cleared"]) + 1
	## 回气束带：清房回血
	var wind := relic_stacks("relic_second_wind")
	if wind > 0:
		_heal(15.0 * float(wind))
	Events.room_cleared.emit(floor)
	## 清房拆门封，允许离开。
	var host_clear := _host()
	if host_clear != null and host_clear.get_child_count() > 0:
		preload("res://scripts/rooms/room_builder.gd").open_door_seals(host_clear.get_child(host_clear.get_child_count() - 1))
	var room_type := str(current_room.get("type", ""))
	if room_type == "elite":
		add_sigils(40)
	elif room_type != "boss":
		add_sigils(10)
	## Boss：区 1 → 进区 2；区 2 → 最终结算。BossController 也会调 on_region_boss_cleared。
	if room_type == "boss":
		_reward_armed = false
		_set_door(false)
		on_region_boss_cleared()
		return
	## 仅战斗/精英开三选一；宝箱/商店/事件走自身内容。
	if auto_reward and _reward_armed and (room_type == "combat" or room_type == "elite"):
		_reward_armed = false
		## 先等死亡演出，再弹三选一；选完后再亮继续门。
		_schedule_reward(36)
	else:
		_reward_armed = false
		if not current_door_options().is_empty():
			_set_door(true)


func _current_wave_controller() -> Node:
	var host := _host()
	if host == null or host.get_child_count() == 0:
		return null
	var room := host.get_child(host.get_child_count() - 1)
	return room.get_node_or_null("WaveController")


func _collect_enemies(node: Node, found: Array[Node]) -> void:
	if node is EnemyController:
		found.append(node)
	for child: Node in node.get_children():
		_collect_enemies(child, found)


func _find_spawn(node: Node) -> Node2D:
	if node.name == "PlayerSpawn" and node is Node2D:
		return node as Node2D
	for child: Node in node.get_children():
		var found := _find_spawn(child)
		if found != null:
			return found
	return null


func _free_host_children() -> void:
	var host := _host()
	if host == null:
		return
	for child: Node in host.get_children():
		child.queue_free()


func _fade_to(target_alpha: float) -> void:
	var rect := _fade_rect()
	if rect == null or not is_instance_valid(rect):
		return
	var start := rect.modulate.a
	for step in FADE_FRAMES:
		if not is_instance_valid(rect):
			return
		var weight := float(step + 1) / float(FADE_FRAMES)
		var color := rect.modulate
		color.a = lerpf(start, target_alpha, weight)
		rect.modulate = color
		await get_tree().physics_frame


func _set_door(show_door: bool) -> void:
	var door := get_tree().get_first_node_in_group("continue_door")
	if door is CanvasItem:
		(door as CanvasItem).visible = show_door


func _host() -> Node:
	return get_tree().get_first_node_in_group("room_host")


func _fade_rect() -> CanvasItem:
	var node := get_tree().get_first_node_in_group("fade_overlay")
	return node as CanvasItem


func _run_player() -> CharacterBody2D:
	var node := get_tree().get_first_node_in_group("run_player")
	return node as CharacterBody2D


func _on_enemy_died(enemy_id: String) -> void:
	if not active:
		return
	run_stats["kills"] = int(run_stats.get("kills", 0)) + 1
	if enemy_id == "frost_lord":
		add_sigils(100)
	else:
		add_sigils(3 + _sigil_rng.randi_range(0, 5))
	var leech := relic_stacks("relic_leech")
	if leech > 0:
		var healed := 3.0 * float(leech)
		_heal(healed)
		var body := bound_player()
		if body != null:
			HitFeel.spawn_number_styled(body, healed, &"heal")
	preload("res://scripts/items/boon_hooks.gd").on_enemy_killed(enemy_id)


func on_region_boss_cleared() -> void:
	## 幂等：Boss 死亡演出与 _mark_cleared 可能各调一次。
	if not active or _region_boss_handled:
		return
	if (_result_ui != null and is_instance_valid(_result_ui)) or _result_pending or _region_advance_pending:
		_region_boss_handled = true
		return
	_region_boss_handled = true
	_reward_armed = false
	_set_door(false)
	if region_index >= 2:
		schedule_result(true, 48)
		return
	_region_advance_pending = true
	_region_advance_target = region_index + 1
	_region_advance_frames = 48


func prepare_region(next: int) -> void:
	## 只换区域图（测试/过渡共用）；不切房。
	region_index = next
	_map_rng.seed = seed + REGION_MAP_OFFSET * next
	region_graph = _generate_region_graph(region_index)
	map = _legacy_map_shadow()
	room_node_id = ""
	_entry_from_id = ""
	_region_boss_handled = false
	_cleared = false


func advance_to_region(next: int) -> void:
	## 保留 Build/遗物/祝福/徽记/HP；换区域图并进入入口房。
	if not active:
		return
	prepare_region(next)
	var entrance := str(region_graph.get("entrance_id", ""))
	if entrance.is_empty():
		push_error("advance_to_region missing entrance")
		schedule_result(true, 0)
		return
	enter_room(entrance)


func _physics_process(_delta: float) -> void:
	_tick_result_delay()
	_tick_region_advance()
	_tick_reward_delay()
	if not active or reward_open:
		return
	for slot in 2:
		if skill_cd_frames[slot] > 0:
			skill_cd_frames[slot] -= 1
	if guard_frames > 0:
		guard_frames -= 1
	if roar_frames > 0:
		roar_frames -= 1
	if rage_pulse_frames > 0:
		rage_pulse_frames -= 1
	if greed_flash_frames > 0:
		greed_flash_frames -= 1


func _tick_result_delay() -> void:
	if not _result_pending:
		return
	if _result_delay_frames > 0:
		_result_delay_frames -= 1
		return
	_result_pending = false
	_spawn_result_ui(_result_pending_victory)


func _tick_region_advance() -> void:
	if not _region_advance_pending:
		return
	if _region_advance_frames > 0:
		_region_advance_frames -= 1
		return
	_region_advance_pending = false
	var target := _region_advance_target
	_region_advance_target = 0
	advance_to_region(target)


func _schedule_reward(delay_frames: int) -> void:
	if reward_open or _reward_pending:
		return
	_reward_pending = true
	_reward_delay_frames = maxi(0, delay_frames)
	if _reward_delay_frames <= 0:
		_reward_pending = false
		offer_standard_reward()


func _tick_reward_delay() -> void:
	if not _reward_pending:
		return
	## 延迟期间若又刷出敌人（波次），取消奖励等待。
	if _rebind_if_room_has_enemies(_room_token):
		_reward_pending = false
		_reward_delay_frames = 0
		_cleared = false
		return
	if _reward_delay_frames > 0:
		_reward_delay_frames -= 1
		return
	_reward_pending = false
	offer_standard_reward()


func _reset_build() -> void:
	vigor = 0
	might = 0
	agility = 0
	sigils = 0
	resolve = 0
	pity = 0
	boon_pity = 0
	reward_cards = []
	skill_slots = [null, null]
	skill_cd_frames = [0, 0]
	guard_frames = 0
	roar_frames = 0
	_reward_armed = false
	_reward_frames = 0
	_sigils_banked = 0
	_held_relics.clear()
	_relic_stacks.clear()
	_slot_boons.clear()
	rage_pulse_frames = 0
	greed_flash_frames = 0
	_sync_might()


func _close_reward() -> void:
	reward_open = false
	reward_cards = []
	_reward_frames = 0
	_reward_pending = false
	_reward_delay_frames = 0
	if _reward_ui != null and is_instance_valid(_reward_ui):
		var host := _reward_ui.get_parent()
		_reward_ui.queue_free()
		if host is CanvasLayer and is_instance_valid(host):
			host.queue_free()
	_reward_ui = null
	var tree := get_tree()
	if tree != null:
		tree.paused = false


func bound_player() -> PlayerController:
	var node := get_tree().get_first_node_in_group("run_player")
	if node is PlayerController:
		return node as PlayerController
	node = get_tree().get_first_node_in_group("player")
	if node is PlayerController:
		return node as PlayerController
	return null


func speed_multiplier() -> float:
	if not active:
		return 1.0
	var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
	return 1.0 + 0.02 * float(agility) + float(BoonHooks.move_speed_bonus())


func attack_frame_scale() -> float:
	if not active or agility <= 0:
		return 1.0
	return pow(0.98, mini(agility, 10))


func skill_cooldown_seconds(slot: int) -> float:
	if slot < 0 or slot >= skill_cd_frames.size():
		return 0.0
	return float(skill_cd_frames[slot]) / 60.0


func relic_stacks(relic_id: String) -> int:
	return int(_relic_stacks.get(relic_id, 0))


func held_relic_ids() -> Array:
	var ids: Array = []
	for relic_id: String in _relic_stacks:
		ids.append(relic_id)
	return ids


func is_active_reward_ui(node: Node) -> bool:
	return _reward_ui == node


func add_sigils(amount: int) -> void:
	if amount <= 0:
		return
	## 纪念品：首清房徽记倍率（仅触发一次）。
	if _keepsake_first_clear_mult > 1.0 and int(run_stats.get("rooms_cleared", 0)) == 1:
		amount = int(round(float(amount) * _keepsake_first_clear_mult))
		_keepsake_first_clear_mult = 1.0
	var greed := relic_stacks("relic_greed")
	var gained := float(amount) * (1.0 + 0.3 * float(greed) + _sigil_gain_bonus)
	sigils += int(round(gained))
	if greed > 0:
		greed_flash_frames = maxi(greed_flash_frames, 18)


## 商店扣费：不足则失败，不为负。
func try_spend_sigils(amount: int) -> bool:
	if amount <= 0:
		return true
	if sigils < amount:
		return false
	sigils -= amount
	return true


func heal_player(amount: float) -> void:
	_heal(amount)


## 内容房遗物抽取（不改 pity / 不消耗奖励 RNG）。
func pick_relic_id(rng: RandomNumberGenerator) -> String:
	_ensure_catalog()
	var ids: Array = _relic_catalog.keys()
	if ids.is_empty():
		return "relic_greed"
	ids.sort()
	return str(ids[rng.randi_range(0, ids.size() - 1)])


## 宝箱开完 / 事件选完 / 商店就绪后调用 → 清房徽记 + 继续门。
func complete_content_room() -> void:
	if not active or _cleared:
		return
	var host := _host()
	if host != null and host.get_child_count() > 0:
		var room := host.get_child(host.get_child_count() - 1)
		if room.has_method("set_content_pending"):
			room.call("set_content_pending", false)
	_mark_cleared()


func _open_route_picker(options: Array) -> void:
	_close_route()
	route_open = true
	_set_door(false)
	var cfg := load("res://data/config/levels.tres") as LevelsConfig
	var timeout := 600
	if cfg != null:
		timeout = cfg.route_timeout_frames
	_route_ui = RoutePicker.new()
	_route_ui.name = "RoutePicker"
	_route_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	OverlayHost.mount(_route_ui, 65)
	_route_ui.setup(options, timeout)
	_route_ui.chosen.connect(_on_route_chosen)
	get_tree().paused = true


func _on_route_chosen(index: int) -> void:
	route_open = false
	_route_ui = null
	get_tree().paused = false
	if not active or room_node_id.is_empty():
		return
	enter_door(index)


func _close_route() -> void:
	route_open = false
	if _route_ui != null and is_instance_valid(_route_ui):
		var host := _route_ui.get_parent()
		_route_ui.queue_free()
		if host is CanvasLayer and is_instance_valid(host):
			host.queue_free()
	_route_ui = null
	if not reward_open:
		get_tree().paused = false


func add_resolve(base_gain: int) -> void:
	if not active or base_gain <= 0:
		return
	var rage := relic_stacks("relic_rage")
	var mult := 1.0 + 0.5 * float(rage)
	var gain := int(round(float(base_gain) * mult))
	resolve = mini(RESOLVE_CAP, resolve + gain)
	if rage > 0 and gain > base_gain:
		rage_pulse_frames = maxi(rage_pulse_frames, 12)


func combat_rng() -> RandomNumberGenerator:
	return _combat_rng


func player_crit_chance(weapon: WeaponDef) -> float:
	var bonus := 0.0
	if weapon != null:
		bonus = weapon.crit_chance_bonus
	var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
	bonus += float(BoonHooks.crit_bonus())
	return Damage.player_crit_chance(bonus, relic_stacks("relic_eye"))


## 按玩家 crit_mode 决定是否暴击。0/1 强制；2 用战斗 RNG。
func roll_player_crit(body: PlayerController) -> bool:
	if body == null:
		return false
	var chance := player_crit_chance(body.weapon)
	return Damage.roll_crit(body.crit_mode, chance, _combat_rng)


## 武器命中后挂灼烧。刷新至 180 帧，每跳 3×当前层；不走 receive_hit。
func apply_ember_on_hit(target: Node) -> void:
	var stacks := relic_stacks("relic_ember")
	if stacks <= 0 or target == null or not target.has_method("apply_burn"):
		return
	target.call("apply_burn", 3.0 * float(stacks), 180)
	if target is Node2D:
		preload("res://scripts/combat/boon_fx.gd").play_relic("relic_ember", (target as Node2D).global_position)


func note_echo_hit(at: Vector2) -> void:
	if relic_stacks("relic_echo") <= 0:
		return
	var body := bound_player()
	if body == null or body.attack_combo_index != 2:
		return
	var parent: Node = body.get_parent()
	if parent == null:
		parent = get_tree().root
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.burst_path(parent, "res://assets/art/fx/skill_spark_frames.tres", at, body.facing, 1.4, false, Color(0.85, 0.7, 1.0))
	preload("res://scripts/combat/boon_fx.gd").play_relic("relic_echo", at)


func outgoing_damage_multiplier() -> float:
	## 遗物/咆哮等「遗物乘区」；祝福乘区见 apply_outgoing_damage / boon_hooks。
	if not active:
		return 1.0
	var mult := 1.0
	if has_permanent_for_run("damage"):
		mult *= 1.05
	if roar_frames > 0:
		mult *= 1.3
	var body := bound_player()
	if body != null and body.attack_combo_index == 2:
		mult *= 1.0 + 0.3 * float(relic_stacks("relic_echo"))
	## 冲势护符：冲刺斩（combo_index=100）伤害 +25%/层
	if body != null and body.attack_combo_index == 100:
		mult *= 1.0 + 0.25 * float(relic_stacks("relic_momentum"))
	return mult


## 玩家打出伤害的完整钩子链（不改 Damage.compute）：
## compute 结果 → +祝福 flat → ×祝福 mult → ×遗物/咆哮 mult。
## ctx: slot/kind/combo_index/target_elite/on_ice/is_proc
func apply_outgoing_damage(base_amount: float, ctx: Dictionary = {}) -> float:
	if base_amount <= 0.0:
		return 0.0
	if bool(ctx.get("is_proc", false)):
		return base_amount
	var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
	var amount := base_amount + float(BoonHooks.damage_flat(ctx))
	amount *= float(BoonHooks.damage_mult(ctx))
	amount *= outgoing_damage_multiplier()
	return maxf(amount, 0.0)


## 二次伤害（祝福/DOT proc）：不触发命中类祝福，不吃祝福 flat。
func deal_proc_damage_around(origin: Vector2, radius: float, damage_amount: float, from_dir: Vector2) -> void:
	if damage_amount <= 0.0:
		return
	_damage_around(origin, radius, damage_amount, from_dir, 0.0)


func add_stat(stat_name: String, amount: int) -> void:
	if amount == 0:
		return
	match stat_name:
		"vigor":
			vigor += amount
			var body := bound_player()
			if body != null:
				var bonus := 20.0
				if body.config != null:
					bonus = body.config.vigor_hp_bonus
					body.max_hp = body.config.max_hp_for_vigor(vigor)
				else:
					body.max_hp = 250.0 + float(vigor) * bonus
				body.hp = minf(body.hp + bonus * float(amount), body.max_hp)
		"might":
			might += amount
			_sync_might()
		"agility":
			agility += amount


func grant_skill(skill_id: String, slot: int = -1) -> void:
	_ensure_catalog()
	if not _skill_catalog.has(skill_id):
		return
	var copy := (_skill_catalog[skill_id] as Resource).duplicate(true) as SkillDef
	var target := slot
	if target < 0:
		target = 0 if skill_slots[0] == null else 1
	target = clampi(target, 0, 1)
	skill_slots[target] = copy
	skill_cd_frames[target] = 0


func try_cast(slot: int) -> bool:
	if not active or slot < 0 or slot > 1:
		return false
	var skill: SkillDef = skill_slots[slot]
	if skill == null or skill_cd_frames[slot] > 0:
		return false
	skill_cd_frames[slot] = roundi(skill.cooldown_seconds * 60.0)
	_execute_skill(skill)
	return true


func try_limit_break() -> bool:
	if not active or resolve < RESOLVE_CAP:
		return false
	var body := bound_player()
	if body == null or body.weapon == null or body.weapon.limit_break == null:
		return false
	resolve = 0
	var attack: AttackDef = body.weapon.limit_break
	var amount := Damage.compute(body.weapon.base_damage, float(might), attack.motion, 0.0, false)
	amount = apply_outgoing_damage(amount, {"slot": "limit", "kind": "limit"})
	_play_limit_fx(body, amount)
	_damage_around(body.global_position, 80.0, amount, body.facing)
	preload("res://scripts/items/boon_hooks.gd").on_limit_break(body, amount)
	return true


func add_relic(relic_id: String) -> int:
	_ensure_catalog()
	if not _relic_catalog.has(relic_id):
		return 0
	if not _held_relics.has(relic_id):
		_held_relics[relic_id] = (_relic_catalog[relic_id] as Resource).duplicate(true)
	var stacks := relic_stacks(relic_id)
	if stacks >= RELIC_STACK_CAP:
		return RELIC_STACK_CAP
	stacks += 1
	_relic_stacks[relic_id] = stacks
	if relic_id == "relic_plume":
		var body := bound_player()
		if body != null:
			body.charges = mini(body.charges + 1, body.max_dash_charges())
	var body2 := bound_player()
	if body2 != null:
		preload("res://scripts/combat/boon_fx.gd").play_relic(relic_id, body2.global_position)
	return stacks


func next_relic_rarity(roll: int) -> String:
	pity += 1
	var rarity := "epic"
	if pity < 8:
		if roll <= 60:
			rarity = "common"
		elif roll <= 90:
			rarity = "rare"
		else:
			rarity = "epic"
	if rarity == "epic":
		pity = 0
	return rarity


func roll_relic() -> RelicDef:
	_ensure_catalog()
	var rarity := next_relic_rarity(_reward_rng.randi_range(1, 100))
	var pool := _relics_of(rarity)
	if pool.is_empty():
		pool = _relics_of("common")
	if pool.is_empty():
		pool = _relics_of("rare")
	if pool.is_empty():
		## 目录异常时兜底，避免越界。
		for relic_id: String in _relic_catalog:
			var r: RelicDef = _relic_catalog[relic_id] as RelicDef
			if r != null:
				return r
		return load("res://data/relics/relic_greed.tres") as RelicDef
	return pool[_reward_rng.randi_range(0, pool.size() - 1)]


func offer_standard_reward() -> void:
	_ensure_catalog()
	var stat_names: Array[String] = ["vigor", "might", "agility"]
	var stat_labels: Dictionary = {"vigor": "生机", "might": "劲力", "agility": "身法"}
	## 奖励 RNG 消耗顺序固定（与旧测回归）：stat → skill/stat → relic；祝福用 _boon_rng 覆盖展示。
	var stat_name: String = stat_names[_reward_rng.randi_range(0, stat_names.size() - 1)]
	var skill_pool: Array = available_skill_ids()
	var skill_card: Dictionary
	if skill_pool.is_empty():
		var second_name: String = stat_names[_reward_rng.randi_range(0, stat_names.size() - 1)]
		skill_card = {"kind": "stat", "stat": second_name, "amount": 2, "title": "%s +2" % str(stat_labels[second_name])}
	else:
		var skill_id: String = str(skill_pool[_reward_rng.randi_range(0, skill_pool.size() - 1)])
		var skill: SkillDef = _skill_catalog[skill_id]
		skill_card = {"kind": "skill", "skill_id": skill_id, "title": skill.display_name}
	var relic := roll_relic()
	var relic_card := {
		"kind": "relic",
		"relic_id": relic.id,
		"title": relic.display_name,
		"rarity": relic.rarity,
	}
	var cards: Array = [
		{"kind": "stat", "stat": stat_name, "amount": 2, "title": "%s +2" % str(stat_labels[stat_name])},
		skill_card,
		relic_card,
	]
	## 祝福覆盖：不消耗 _reward_rng；精英房提高出率与稀有度。
	var room_type := str(current_room.get("type", "combat"))
	var boon_chance := 0.4
	if room_type == "elite":
		boon_chance = 0.7
	elif room_type == "boss":
		boon_chance = 0.85
	if _boon_rng.randf_range(0.0, 1.0) < boon_chance:
		var boon_card := roll_boon_card(room_type)
		if not boon_card.is_empty():
			## 精英/Boss 偏向替换遗物位；普通替换技能位。
			if room_type == "elite" or room_type == "boss":
				cards[2] = boon_card
			else:
				cards[1] = boon_card
	offer_reward(cards)


func offer_reward(cards: Array) -> void:
	if reward_open or cards.is_empty():
		return
	## 场上还有怪就不弹（防与击杀演出重叠）。
	if _rebind_if_room_has_enemies(_room_token):
		_cleared = false
		_reward_armed = true
		return
	reward_cards = cards
	reward_open = true
	_reward_frames = 0
	_set_door(false)
	_reward_ui = RewardPicker.new()
	_reward_ui.name = "RewardPicker"
	_reward_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	OverlayHost.mount(_reward_ui, 64)
	get_tree().paused = true


func note_reward_frame() -> void:
	if not reward_open:
		return
	_reward_frames += 1
	if _reward_frames >= reward_timeout_frames:
		choose_reward(0)


func choose_reward(index: int) -> void:
	if not reward_open or reward_cards.is_empty():
		return
	reward_open = false
	preload("res://scripts/audio/audio_manager.gd").cue("pickup")
	var picked: int = clampi(index, 0, reward_cards.size() - 1)
	_apply_card(reward_cards[picked])
	if _reward_ui != null and is_instance_valid(_reward_ui):
		var host := _reward_ui.get_parent()
		_reward_ui.queue_free()
		if host is CanvasLayer and is_instance_valid(host):
			host.queue_free()
	_reward_ui = null
	get_tree().paused = false
	if _cleared and active and not current_door_options().is_empty():
		_set_door(true)
	reward_resolved.emit()


func _apply_card(card: Dictionary) -> void:
	match str(card.get("kind", "")):
		"stat":
			add_stat(str(card.get("stat", "might")), int(card.get("amount", 2)))
		"skill":
			grant_skill(str(card.get("skill_id", "")))
		"relic":
			add_relic(str(card.get("relic_id", "")))
		"boon":
			add_boon(str(card.get("boon_id", "")), str(card.get("rarity", "common")))
			preload("res://scripts/audio/audio_manager.gd").cue("boon")


func _ensure_catalog() -> void:
	if not _skill_catalog.is_empty() and not _boon_catalog.is_empty():
		return
	if _skill_catalog.is_empty():
		for skill_id: String in ["sk_thrust", "sk_whirl", "sk_guard", "sk_shot", "sk_roar", "sk_blink"]:
			_skill_catalog[skill_id] = load("res://data/skills/%s.tres" % skill_id)
		for relic_id: String in ["relic_leech", "relic_ember", "relic_plume", "relic_rage", "relic_thorns", "relic_eye", "relic_echo", "relic_greed", "relic_momentum", "relic_second_wind"]:
			var loaded = load("res://data/relics/%s.tres" % relic_id)
			if loaded != null:
				_relic_catalog[relic_id] = loaded
	if _boon_catalog.is_empty():
		for patron_id: String in ["patron_thorn", "patron_frost", "patron_stone", "patron_wild"]:
			_patron_catalog[patron_id] = load("res://data/patrons/%s.tres" % patron_id)
			var dir_path := "res://data/boons/%s" % patron_id
			var dir := DirAccess.open(dir_path)
			if dir == null:
				continue
			dir.list_dir_begin()
			var fname := dir.get_next()
			while fname != "":
				if not dir.current_is_dir() and fname.ends_with(".tres"):
					var path := "%s/%s" % [dir_path, fname]
					var boon := load(path) as BoonDef
					if boon != null and boon.id != "":
						_boon_catalog[boon.id] = boon
				fname = dir.get_next()
			dir.list_dir_end()


func _relics_of(rarity: String) -> Array:
	var pool: Array = []
	for relic_id: String in _relic_catalog:
		var relic: RelicDef = _relic_catalog[relic_id] as RelicDef
		if relic == null:
			continue
		if relic.rarity == rarity:
			pool.append(relic)
	return pool


func _sync_might() -> void:
	var body := bound_player()
	if body != null:
		body.might = might


func _heal(amount: float) -> void:
	var body := bound_player()
	if body == null:
		return
	body.hp = minf(body.hp + amount, body.max_hp)


func _execute_skill(skill: SkillDef) -> void:
	var body := bound_player()
	if body == null:
		return
	var amount := _skill_damage(skill)
	preload("res://scripts/items/boon_hooks.gd").on_skill_cast(skill.id if skill != null else "", body)
	var radius := skill.radius if skill.radius > 0.0 else 40.0
	var knock := skill.knockback
	var parent: Node = body.get_parent()
	if parent == null:
		parent = get_tree().root
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	match skill.effect:
		"thrust":
			var leap := skill.dash_distance if skill.dash_distance > 0.0 else 120.0
			var sprite := body.get_node_or_null("Sprite2D") as AnimatedSprite2D
			if sprite != null:
				HitFeel.spawn_ghost(sprite, parent)
			body.global_position += body.facing * leap
			if sprite != null:
				HitFeel.spawn_ghost(sprite, parent)
			Fx.burst_path(parent, "res://assets/art/fx/skill_thrust_frames.tres", body.global_position + body.facing * 20.0, body.facing, 1.9, true, Color(0.75, 1.0, 0.85))
			Fx.burst_path(parent, "res://assets/art/fx/skill_plant_frames.tres", body.global_position + body.facing * 12.0, body.facing, 1.6, true, Color(0.7, 1.0, 0.75))
			Fx.burst_path(parent, "res://assets/art/fx/skill_spark_frames.tres", body.global_position, body.facing, 1.2, false)
			Fx.flash_body(body, Color(0.7, 1.0, 0.75))
			Fx.shake(0.32)
			AudioCue.cue("skill_thrust")
			_damage_around(body.global_position, radius, amount, body.facing, knock)
		"whirl":
			## 半径对齐技能 radius（现网 120；表现按半径缩放）。
			var whirl_scale := maxf(1.6, radius / 50.0)
			Fx.burst_path(parent, "res://assets/art/fx/skill_circular_frames.tres", body.global_position, body.facing, whirl_scale, false, Color(0.75, 1.0, 0.95))
			Fx.burst_path(parent, "res://assets/art/fx/skill_whirl_frames.tres", body.global_position, body.facing, 2.3, false, Color(0.7, 0.95, 1.0))
			Fx.burst_path(parent, "res://assets/art/fx/skill_smoke_frames.tres", body.global_position, body.facing, 1.8, false, Color(0.85, 0.85, 0.8, 0.85))
			Fx.flash_body(body, Color(0.75, 0.95, 1.0))
			Fx.shake(0.4)
			AudioCue.cue("skill_whirl")
			_damage_around(body.global_position, radius, amount, body.facing, knock)
		"guard":
			var guard_sec := skill.duration_seconds if skill.duration_seconds > 0.0 else 2.0
			guard_frames = roundi(guard_sec * 60.0)
			body.start_invuln_frames(roundi(0.2 * 60.0))
			Fx.burst_path(parent, "res://assets/art/fx/skill_guard_frames.tres", body.global_position, body.facing, 2.5, false, Color(0.55, 0.85, 1.0))
			Fx.follow_aura(body, "res://assets/art/fx/skill_guard_frames.tres", guard_frames, 2.2, Color(0.55, 0.85, 1.0, 0.85))
			Fx.flash_body(body, Color(0.6, 0.85, 1.0), 0.25)
			AudioCue.cue("skill_guard")
		"shot":
			Fx.burst_path(parent, "res://assets/art/fx/skill_spark_frames.tres", body.global_position + body.facing * 12.0, body.facing, 1.5, false)
			AudioCue.cue("skill_shot")
			_spawn_shot(body, amount, knock, radius)
		"roar":
			var roar_sec := skill.duration_seconds if skill.duration_seconds > 0.0 else 5.0
			roar_frames = roundi(roar_sec * 60.0)
			Fx.burst_path(parent, "res://assets/art/fx/skill_ring_frames.tres", body.global_position, body.facing, 2.8, false, Color(1.0, 0.85, 0.45))
			Fx.burst_path(parent, "res://assets/art/fx/skill_circular_frames.tres", body.global_position, body.facing, 2.4, false, Color(1.0, 0.9, 0.5, 0.7))
			Fx.follow_aura(body, "res://assets/art/fx/skill_aura_frames.tres", roar_frames, 2.4, Color(1.0, 0.85, 0.45))
			Fx.flash_body(body, Color(1.0, 0.8, 0.4), 0.3)
			Fx.punch()
			Fx.shake(0.28)
			AudioCue.cue("skill_roar")
		"blink":
			var from := body.global_position
			var step := skill.dash_distance if skill.dash_distance > 0.0 else 140.0
			Fx.burst_path(parent, "res://assets/art/fx/skill_smoke_frames.tres", from, body.facing, 1.8, false, Color(0.85, 0.7, 1.0))
			var sprite2 := body.get_node_or_null("Sprite2D") as AnimatedSprite2D
			if sprite2 != null:
				HitFeel.spawn_ghost(sprite2, parent)
			body.global_position += body.facing * step
			var invuln_sec := skill.duration_seconds if skill.duration_seconds > 0.0 else 0.2
			body.start_invuln_frames(roundi(invuln_sec * 60.0))
			Fx.burst_path(parent, "res://assets/art/fx/skill_ring_frames.tres", body.global_position, body.facing, 2.0, false, Color(0.85, 0.7, 1.0))
			Fx.flash_body(body, Color(0.85, 0.7, 1.0))
			AudioCue.cue("skill_blink")
			if amount > 0.0:
				_damage_around(body.global_position, radius, amount, body.facing, knock)


func _play_limit_fx(body: PlayerController, _amount: float) -> void:
	var parent: Node = body.get_parent()
	if parent == null:
		parent = get_tree().root
	var AudioCue = preload("res://scripts/audio/audio_manager.gd")
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	var wid := body.weapon.id if body.weapon != null else "sword"
	match wid:
		"dagger":
			## 视觉多段突刺；总伤害仍一次结算。
			for i in 3:
				var tip := body.global_position + body.facing * (18.0 + float(i) * 14.0)
				Fx.burst_path(parent, "res://assets/art/fx/skill_thrust_frames.tres", tip, body.facing, 1.4, true, Color(0.85, 0.95, 1.0))
			Fx.shake(0.3)
			AudioCue.cue("limit_dagger")
		"spear":
			## 投矛破限：一线突进多段火花。
			for i in 4:
				var tip2 := body.global_position + body.facing * (22.0 + float(i) * 18.0)
				Fx.burst_path(parent, "res://assets/art/fx/skill_thrust_frames.tres", tip2, body.facing, 1.6, true, Color(0.55, 0.95, 0.65))
			Fx.shake(0.38)
			AudioCue.cue("limit_spear")
		"axe":
			Fx.burst_path(parent, "res://assets/art/fx/explosion_frames.tres", body.global_position, body.facing, 2.6, false, Color(1.0, 0.75, 0.45))
			Fx.burst_path(parent, "res://assets/art/fx/skill_ring_frames.tres", body.global_position, body.facing, 3.0, false, Color(0.95, 0.7, 0.4))
			Fx.burst_path(parent, "res://assets/art/fx/skill_smoke_frames.tres", body.global_position, body.facing, 2.2, false)
			Fx.shake(0.55)
			Fx.punch()
			AudioCue.cue("limit_axe")
		_:
			## 长剑：前方宽弧，表现尺度对齐 80 判定半径。
			var arc_at := body.global_position + body.facing * 28.0
			Fx.burst_path(parent, "res://assets/art/fx/skill_whirl_frames.tres", arc_at, body.facing, 80.0 / 40.0, true, Color(0.85, 1.0, 0.9))
			Fx.burst_path(parent, "res://assets/art/fx/skill_circular_frames.tres", arc_at, body.facing, 2.2, false, Color(0.8, 1.0, 0.85))
			Fx.shake(0.42)
			AudioCue.cue("limit_sword")
	Fx.flash_body(body, Color(1.0, 0.95, 0.7), 0.22)


func _skill_damage(skill: SkillDef) -> float:
	var amount := skill.damage
	if amount <= 0.0:
		return 0.0
	amount += float(might) * 2.0
	return apply_outgoing_damage(amount, {"slot": "skill0", "kind": "skill"})


func _spawn_shot(body: PlayerController, damage_amount: float, knockback: float = 0.0, radius: float = 10.0) -> void:
	var shot := (load("res://scripts/items/skill_shot.gd") as GDScript).new() as Area2D
	shot.global_position = body.global_position + body.facing * 16.0
	shot.call("setup", body.facing, damage_amount, knockback, radius)
	var parent := body.get_parent()
	if parent == null:
		parent = get_tree().root
	parent.add_child(shot)


func _damage_around(origin: Vector2, radius: float, damage_amount: float, from_dir: Vector2, knockback: float = 0.0) -> void:
	if damage_amount <= 0.0:
		return
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if not node is Node2D or not node.has_method("receive_hit"):
			continue
		var body := node as Node2D
		if origin.distance_to(body.global_position) > radius:
			continue
		node.receive_hit(damage_amount, knockback, from_dir)


func reflect_thorns() -> void:
	var stacks := relic_stacks("relic_thorns")
	var BoonHooks = preload("res://scripts/items/boon_hooks.gd")
	var bonus_pct := float(BoonHooks.reflect_bonus_pct())
	var body := bound_player()
	if (stacks <= 0 and bonus_pct <= 0.0) or body == null:
		return
	var parent: Node = body.get_parent()
	if parent == null:
		parent = get_tree().root
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.burst_path(parent, "res://assets/art/fx/skill_ring_frames.tres", body.global_position, body.facing, 2.0, false, Color(0.55, 1.0, 0.55))
	var base := 20.0 * float(maxi(stacks, 1))
	if stacks <= 0:
		base = 12.0
	base *= 1.0 + bonus_pct
	deal_proc_damage_around(body.global_position, 80.0, base, body.facing)


func held_boons() -> Array:
	var out: Array = []
	for slot_key: Variant in _slot_boons.keys():
		out.append(_slot_boons[slot_key])
	return out


func boon_in_slot(slot: String) -> Dictionary:
	if _slot_boons.has(slot):
		return (_slot_boons[slot] as Dictionary).duplicate(true)
	return {}


func held_boon_ids() -> Array:
	var ids: Array = []
	for slot_key: Variant in _slot_boons.keys():
		ids.append(str((_slot_boons[slot_key] as Dictionary).get("id", "")))
	return ids


func next_boon_rarity(roll: int, room_type: String = "combat") -> String:
	## 与遗物 pity 分轨。权重占位 60/25/12/3；精英/Boss 上移。
	boon_pity += 1
	var r := roll
	if room_type == "elite":
		r = mini(100, r + 15)
	elif room_type == "boss":
		r = mini(100, r + 25)
	var rarity := "hero"
	if boon_pity < 10:
		if r <= 60:
			rarity = "common"
		elif r <= 85:
			rarity = "rare"
		elif r <= 97:
			rarity = "epic"
		else:
			rarity = "hero"
	if rarity == "epic" or rarity == "hero":
		boon_pity = 0
	return rarity


func roll_boon_card(room_type: String = "combat") -> Dictionary:
	_ensure_catalog()
	if _boon_catalog.is_empty():
		return {}
	var rarity := next_boon_rarity(_boon_rng.randi_range(1, 100), room_type)
	var ids: Array = _boon_catalog.keys()
	ids.sort()
	var boon_id := str(ids[_boon_rng.randi_range(0, ids.size() - 1)])
	var def: BoonDef = _boon_catalog[boon_id]
	var patron: PatronDef = _patron_catalog.get(def.patron_id) as PatronDef
	var replace_hint := ""
	if _slot_boons.has(def.slot):
		var cur: Dictionary = _slot_boons[def.slot]
		if str(cur.get("id", "")) != boon_id:
			replace_hint = "替换 %s" % str(cur.get("display_name", cur.get("id", "")))
		elif int(cur.get("level", 1)) >= BOON_LEVEL_CAP:
			replace_hint = "满级→徽记%d" % BOON_MAX_CONVERT_SIGILS
		else:
			replace_hint = "升级 %d→%d" % [int(cur.get("level", 1)), int(cur.get("level", 1)) + 1]
	return {
		"kind": "boon",
		"boon_id": boon_id,
		"title": def.display_name,
		"rarity": rarity,
		"slot": def.slot,
		"patron_id": def.patron_id,
		"patron_name": patron.display_name if patron != null else def.patron_id,
		"level_hint": replace_hint,
		"short_effect": def.short_effect,
		"description": def.description,
	}


## 返回：1=新获得/替换，2..=新等级，-1=满级转徽记，0=失败。
func add_boon(boon_id: String, rarity: String = "common") -> int:
	_ensure_catalog()
	if not _boon_catalog.has(boon_id):
		return 0
	var def: BoonDef = (_boon_catalog[boon_id] as BoonDef).duplicate(true) as BoonDef
	var slot := def.slot
	if _slot_boons.has(slot):
		var cur: Dictionary = _slot_boons[slot]
		if str(cur.get("id", "")) == boon_id:
			var lv := int(cur.get("level", 1))
			if lv >= BOON_LEVEL_CAP or lv >= def.max_level:
				add_sigils(BOON_MAX_CONVERT_SIGILS)
				return -1
			lv += 1
			cur["level"] = lv
			cur["rarity"] = rarity if _rarity_rank(rarity) >= _rarity_rank(str(cur.get("rarity", "common"))) else str(cur.get("rarity", "common"))
			_slot_boons[slot] = cur
			_fx_boon_gain(str(cur.get("display_name", def.display_name)), rarity)
			return lv
	## 同槽不同祝福：直接覆盖
	_slot_boons[slot] = {
		"id": def.id,
		"display_name": def.display_name,
		"patron_id": def.patron_id,
		"slot": slot,
		"effect_id": def.effect_id,
		"param_a": def.param_a,
		"param_b": def.param_b,
		"max_level": def.max_level,
		"short_effect": def.short_effect,
		"description": def.description,
		"level": 1,
		"rarity": rarity,
	}
	_fx_boon_gain(def.display_name, rarity)
	Meta.set_dialogue_flag("ever_got_boon", true)
	return 1


func _fx_boon_gain(title: String, rarity: String) -> void:
	var body := bound_player()
	if body == null:
		return
	var color := Color(0.75, 0.9, 1.0, 1.0)
	match rarity:
		"rare":
			color = Color(0.45, 0.75, 1.0, 1.0)
		"epic":
			color = Color(0.75, 0.5, 1.0, 1.0)
		"hero":
			color = Color(1.0, 0.75, 0.3, 1.0)
	## Patron 遭遇加强：双脉冲 + 轻震 + 全屏闪一下色带感。
	HitFeel.proc_pulse(body.global_position, color, title)
	HitFeel.proc_pulse(body.global_position + Vector2(0, -18), color.lightened(0.2), "")
	var Fx = preload("res://scripts/combat/skill_fx.gd")
	Fx.shake(0.22 if rarity == "common" else 0.35)
	Fx.burst_path(body.get_parent() if body.get_parent() else body, "res://assets/art/fx/skill_spark_frames.tres", body.global_position, body.facing, 1.6, false, color)
	preload("res://scripts/audio/audio_manager.gd").cue("boon")


func _rarity_rank(rarity: String) -> int:
	match rarity:
		"hero":
			return 3
		"epic":
			return 2
		"rare":
			return 1
		_:
			return 0


func build_summary() -> String:
	var skill_names: PackedStringArray = []
	for slot in skill_slots:
		if slot is SkillDef:
			skill_names.append((slot as SkillDef).display_name)
	var relic_names: PackedStringArray = []
	for relic_id: String in _relic_stacks:
		var held: RelicDef = _held_relics.get(relic_id) as RelicDef
		var label := relic_id if held == null else held.display_name
		relic_names.append("%s×%d" % [label, int(_relic_stacks[relic_id])])
	var boon_names: PackedStringArray = []
	for slot_key: Variant in _slot_boons.keys():
		var b: Dictionary = _slot_boons[slot_key]
		boon_names.append("%sLv%d" % [str(b.get("display_name", b.get("id", ""))), int(b.get("level", 1))])
	var skill_text := "无" if skill_names.is_empty() else ", ".join(skill_names)
	var relic_text := "无" if relic_names.is_empty() else ", ".join(relic_names)
	var boon_text := "无" if boon_names.is_empty() else ", ".join(boon_names)
	return "生机%d 劲力%d 身法%d 技能%s 遗物%s 祝福%s" % [vigor, might, agility, skill_text, relic_text, boon_text]


func available_weapon_ids() -> Array[String]:
	var ids: Array[String] = ["sword"]
	if Meta.is_unlocked("dagger"):
		ids.append("dagger")
	if Meta.is_unlocked("spear"):
		ids.append("spear")
	if Meta.is_unlocked("axe"):
		ids.append("axe")
	return ids


func available_skill_ids() -> Array[String]:
	_ensure_catalog()
	var ids: Array[String] = []
	for skill_id: String in ["sk_shot", "sk_whirl", "sk_thrust", "sk_blink", "sk_guard", "sk_roar"]:
		if Meta.is_unlocked(skill_id):
			ids.append(skill_id)
	if ids.is_empty():
		ids = ["sk_shot", "sk_whirl", "sk_thrust"]
	return ids


func _bank_run_sigils() -> void:
	var pending := sigils - _sigils_banked
	if pending <= 0:
		return
	Meta.add_sigils(pending)
	Meta.save()
	_sigils_banked = sigils


## 即时结算（败北/测试）。通关请用 schedule_result，等死亡演出后再弹。
func show_result(victory: bool) -> void:
	_result_pending = false
	_result_delay_frames = 0
	_spawn_result_ui(victory)


## Boss 击杀后延迟结算，避免与尸体/爆炸叠在一起。默认约 0.8s。
func schedule_result(victory: bool, delay_frames: int = 48) -> void:
	if (_result_ui != null and is_instance_valid(_result_ui)) or _result_pending:
		return
	_result_pending = true
	_result_pending_victory = victory
	_result_delay_frames = maxi(0, delay_frames)
	result_victory = victory
	_reward_armed = false
	_bank_run_sigils()
	if _result_delay_frames <= 0:
		_result_pending = false
		_spawn_result_ui(victory)


func _spawn_result_ui(victory: bool) -> void:
	if _result_ui != null and is_instance_valid(_result_ui):
		return
	result_victory = victory
	skip_result_departure = false
	_reward_armed = false
	_bank_run_sigils()
	Meta.note_run_result(victory)
	preload("res://scripts/story/keepsake_catalog.gd").clear_run_equip()
	Meta.save()
	_result_ui = ResultScreen.new()
	_result_ui.name = "ResultScreen"
	var OverlayHost = load("res://scripts/ui/overlay_host.gd")
	OverlayHost.mount(_result_ui, 70)


func dismiss_result() -> void:
	skip_result_departure = true
	_result_pending = false
	_result_delay_frames = 0
	if _result_ui != null and is_instance_valid(_result_ui):
		var host := _result_ui.get_parent()
		_result_ui.queue_free()
		if host is CanvasLayer and is_instance_valid(host):
			host.queue_free()
	_result_ui = null
