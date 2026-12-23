extends Node

const FRAME_LIMIT := 22 * 60 * 60

var _frame: int = 0
var _floor: int = 0
var _floor_start: int = 0
var _floor_type: String = ""
var _floor_cards: int = 0
var _rows: PackedStringArray = PackedStringArray()
var _cards: int = 0
var _attack_up: bool = false
var _dash_up: bool = false
var _continue_sent: bool = false
var _done: bool = false
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 2000
	_capture_meta()
	Run.start_run(42)
	print("MAP")
	print(Run.map_canonical())
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	_floor = Run.floor
	_floor_type = str(Run.current_room.get("type", ""))
	_floor_cards = 0


func _physics_process(_delta: float) -> void:
	if _done:
		return
	_frame += 1
	if _frame % 120 == 0:
		_write_status()
	if _frame > FRAME_LIMIT:
		_close_floor()
		print("RUN_MEASURE TIMEOUT")
		_shutdown(1)
		return
	if Run.floor != _floor and Run.floor > 0:
		_close_floor()
		_floor = Run.floor
		_floor_start = _frame
		_floor_type = str(Run.current_room.get("type", ""))
		_floor_cards = _cards
		_continue_sent = false
	if Run._result_ui != null and is_instance_valid(Run._result_ui):
		Run.skip_result_departure = true
		_close_floor()
		_print_summary(Run.result_victory)
		_shutdown(0 if Run.result_victory else 1)
		return
	_steer()


func _close_floor() -> void:
	var frames := _frame - _floor_start
	var gained := _cards - _floor_cards
	_rows.append("%d %s %.1f %d" % [_floor, _floor_type, frames / 60.0, gained])


func _print_summary(victory: bool) -> void:
	var total := 0.0
	var boss_sec: Array[float] = []
	var rooms := 0
	for row in _rows:
		var parts := row.split(" ")
		var seconds := float(parts[2])
		total += seconds
		rooms += 1
		print("FLOOR %s" % row)
		if parts[1] == "boss":
			boss_sec.append(seconds)
	print("REGION %d" % int(Run.region_index))
	print("ROOMS %d" % rooms)
	print("KILLS %d" % int(Run.run_stats.get("kills", 0)))
	if boss_sec.size() > 0:
		print("BOSS_SECONDS %.1f" % boss_sec[0])
	if boss_sec.size() > 1:
		print("BOSS2_SECONDS %.1f" % boss_sec[1])
	print("DEATHS %d" % (0 if victory else 1))
	print("CARDS %d" % _cards)
	print("TOTAL_SECONDS %.1f" % total)
	print("TOTAL_MINUTES %.2f" % (total / 60.0))
	print("RESULT %s" % ("clear" if victory else "defeat"))


func _steer() -> void:
	if Run.reward_open:
		_cards += 1
		_release_inputs()
		Run.choose_reward(0)
		return
	if Run.route_open and Run._route_ui != null and is_instance_valid(Run._route_ui):
		_release_inputs()
		if Run._route_ui.has_method("pick"):
			Run._route_ui.call("pick", 0)
		else:
			Run._on_route_chosen(0)
		return
	## 内容房：事件/宝箱/商店不靠杀怪开门。
	if _resolve_content_room():
		_release_inputs()
		return
	var player := get_tree().get_first_node_in_group("run_player") as PlayerController
	if player == null or player.hp <= 0.0:
		_release_inputs()
		return
	player.start_invuln_frames(9999)
	var foe := _nearest(player)
	var door := get_tree().get_first_node_in_group("continue_door") as CanvasItem
	if foe == null and door != null and door.visible and not _continue_sent and not Run._busy:
		_continue_sent = true
		_release_inputs()
		Run.continue_to_next_floor()
		return
	if foe == null:
		## 已清房但门未亮：强制 complete / continue。
		if bool(Run.get("_cleared")) and not Run._busy and not _continue_sent:
			var opts: Array = Run.current_door_options()
			if not opts.is_empty():
				_continue_sent = true
				Run.continue_to_next_floor()
		_release_inputs()
		return
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as EnemyController
		if other != null and is_instance_valid(other):
			other.ai_enabled = other == foe
	_release_dash()
	if not player.is_dashing():
		var behind := -foe.facing
		if behind.length_squared() < 0.01:
			behind = Vector2.LEFT
		behind = behind.normalized()
		player.global_position = foe.global_position + behind * 30.0
		player.velocity = Vector2.ZERO
		player.set_facing(-behind)
	_release_move()
	if _attack_up:
		Input.action_release("light_attack")
		_attack_up = false
	else:
		Input.action_press("light_attack")
		_attack_up = true


func _in_front(foe: EnemyController, player: PlayerController) -> bool:
	var to_player := player.global_position - foe.global_position
	if to_player.length_squared() < 0.001 or foe.facing.length_squared() < 0.001:
		return false
	return absf(foe.facing.angle_to(to_player)) <= deg_to_rad(60.0)


func _write_status() -> void:
	var player := get_tree().get_first_node_in_group("run_player") as PlayerController
	var hp := -1.0 if player == null else player.hp
	var foe_hp := 0.0
	var foe_n := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyController
		if enemy == null or enemy.hp <= 0.0:
			continue
		foe_hp += enemy.hp
		foe_n += 1
	var file := FileAccess.open("user://measure_status.txt", FileAccess.WRITE)
	if file == null:
		return
	file.store_string("frame=%d floor=%d type=%s player_hp=%.1f foes=%d foe_hp=%.0f cards=%d\n" % [_frame, Run.floor, _floor_type, hp, foe_n, foe_hp, _cards])
	file.close()


func _resolve_content_room() -> bool:
	var host := get_tree().get_first_node_in_group("room_host") as Node
	if host == null or host.get_child_count() == 0:
		return false
	var room: Node = host.get_child(0)
	var panel := room.get_node_or_null("EventPanel")
	if panel != null and not bool(panel.get("resolved")):
		panel.call("choose", 0)
		return true
	var chest := room.get_node_or_null("TreasureChest")
	if chest != null and not bool(chest.get("opened")):
		if chest.has_method("_open"):
			chest.call("_open")
		elif chest.has_method("open"):
			chest.call("open")
		return true
	if room.get_node_or_null("ShopStall") != null and not bool(Run.get("_cleared")):
		Run.complete_content_room()
		return true
	return false


func _nearest(player: PlayerController) -> EnemyController:
	var best: EnemyController = null
	var best_dist := 100000.0
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyController
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.hp <= 0.0 or enemy.state == EnemyController.StateKind.DIE:
			continue
		var dist := player.global_position.distance_to(enemy.global_position)
		var threat := dist
		if enemy.definition != null and enemy.definition.block_ratio > 0.0:
			threat += 400.0
		if threat < best_dist:
			best = enemy
			best_dist = threat
	return best


func _pulse_dash(direction: Vector2) -> void:
	_hold_dir(direction)
	if _dash_up:
		Input.action_release("dash")
		_dash_up = false
	else:
		Input.action_press("dash")
		_dash_up = true


func _release_dash() -> void:
	if _dash_up:
		Input.action_release("dash")
		_dash_up = false


func _hold_dir(direction: Vector2) -> void:
	_release_move()
	if direction.x > 6.0:
		Input.action_press("move_right")
	elif direction.x < -6.0:
		Input.action_press("move_left")
	if direction.y > 6.0:
		Input.action_press("move_down")
	elif direction.y < -6.0:
		Input.action_press("move_up")


func _release_move() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_up")
	Input.action_release("move_down")


func _release_inputs() -> void:
	_release_move()
	_release_dash()
	Input.action_release("light_attack")
	_attack_up = false


func _shutdown(code: int) -> void:
	_done = true
	_release_inputs()
	_restore_meta()
	get_tree().paused = false
	Run.end_run()
	get_tree().quit(code)


func _capture_meta() -> void:
	_had_main = FileAccess.file_exists(Meta.SAVE_PATH)
	_had_bak = FileAccess.file_exists(Meta.BAK_PATH)
	if _had_main:
		_saved_main = FileAccess.get_file_as_string(Meta.SAVE_PATH)
	if _had_bak:
		_saved_bak = FileAccess.get_file_as_string(Meta.BAK_PATH)


func _restore_meta() -> void:
	_write_meta(Meta.SAVE_PATH, _saved_main, _had_main)
	_write_meta(Meta.BAK_PATH, _saved_bak, _had_bak)
	Meta.load_save()


func _write_meta(path: String, contents: String, existed: bool) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if not existed:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(contents)
	file.close()
