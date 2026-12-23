extends Node

const MOVES: Array[String] = ["triple", "sweep", "spike", "summon", "feint", "pillar"]

var _failures: PackedStringArray = PackedStringArray()
var _saved_main := ""
var _saved_bak := ""
var _had_main := false
var _had_bak := false


func _ready() -> void:
	_run()


func _run() -> void:
	_capture_meta()
	Run.start_run(6)
	Run.floor = 7
	Run.sigils = 12
	Run.vigor = 1
	Run.might = 2
	var room := (load("res://scenes/rooms/room_boss.tscn") as PackedScene).instantiate()
	add_child(room)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	player.position = Vector2(180, 288)
	player.hp = 5000.0
	player.max_hp = 5000.0
	add_child(player)
	await get_tree().physics_frame
	var boss := room.get_node("Boss") as BossController
	for move_id: String in MOVES:
		print("STARTUP %s %s" % [move_id, boss.startup_text(move_id)])
		boss.debug_execute(move_id)
		if not await _wait_move(boss, move_id, 500):
			_fail("move %s did not finish" % move_id)
	if boss.summon_count < 2:
		_fail("summon did not create 2 archers")
	if boss.thrusts_done < 3:
		_fail("triple thrust count %d" % boss.thrusts_done)
	if not boss.feint_done:
		_fail("feint pause did not run")
	if int(boss.pillar_drops) < 1:
		_fail("pillar drop did not run")
	else:
		print("PILLAR_DROPS %d" % boss.pillar_drops)
	var entrance := room.get_node("EntranceLock/CollisionShape2D") as CollisionShape2D
	if entrance.disabled:
		_fail("entrance lock was open")
	## 1600 HP：打到半血切阶段
	boss.receive_hit(800.0, 0.0, Vector2.RIGHT)
	print("PHASE2_AT %.0f/%.0f" % [boss.phase2_hp, boss.definition.max_hp])
	if not boss.phase2 or boss.phase2_hp > boss.definition.max_hp * 0.5:
		_fail("phase 2 did not start at half hp")
	if not bool(boss.phase2_ring_spawned):
		_fail("phase2 ice ring not spawned")
	boss.debug_execute("spike")
	if not await _wait_move(boss, "spike", 200):
		_fail("phase 2 spike did not finish")
	print("ICE_FRAMES %d" % boss.spawned_ice_frames)
	if boss.spawned_ice_frames != 180:
		_fail("phase 2 ice should last 180 frames")
	player.hp = 30.0
	player.receive_hit(100.0, 0.0, Vector2.LEFT)
	if not _result_is("败北", false):
		_fail("player death did not open defeat result")
	else:
		_print_result("DEFEAT")
	Run.dismiss_result()
	## H6：区 1 Boss 击杀改走区过渡；本测用 region_index=2 验证最终结算路径。
	Run.region_index = 2
	Run._region_boss_handled = false
	boss.receive_hit(2000.0, 0.0, Vector2.RIGHT)
	if not room.exit_open:
		_fail("boss death did not open the exit")
	## 通关结算有死亡演出延迟（约 48 帧）。
	var saw_clear := false
	for _i in 90:
		if _result_is("通关", true) or _result_is("寒霜已破", true):
			saw_clear = true
			break
		await get_tree().physics_frame
	if not saw_clear:
		_fail("boss death did not open victory result")
	else:
		_print_result("CLEAR")
	_finish()


func _wait_move(boss: BossController, move_id: String, timeout: int) -> bool:
	for _i in timeout:
		if boss.finished_moves.has(move_id):
			return true
		await get_tree().physics_frame
	return false


func _result_is(title: String, victory: bool) -> bool:
	var screen := Run._result_ui
	if screen == null or not is_instance_valid(screen):
		return false
	if screen.get_node("TitleLabel").text != title:
		return false
	if screen.get_node("UnlockLabel").visible != victory:
		return false
	if screen.get_node("KillsLabel").text != "击杀 %d" % int(Run.run_stats.get("kills", 0)):
		return false
	if screen.get_node("FloorLabel").text != "层数 %d" % Run.floor:
		return false
	if screen.get_node("SigilLabel").text != "徽记 %d" % Run.sigils:
		return false
	if screen.get_node("BuildLabel").text != Run.build_summary():
		return false
	return true


func _print_result(tag: String) -> void:
	var screen := Run._result_ui
	print("%s %s | %s | %s | %s | %s | %s" % [
		tag,
		screen.get_node("TitleLabel").text,
		screen.get_node("KillsLabel").text,
		screen.get_node("FloorLabel").text,
		screen.get_node("RoomsLabel").text,
		screen.get_node("BuildLabel").text,
		screen.get_node("SigilLabel").text,
	])
	if screen.get_node("UnlockLabel").visible:
		print("UNLOCK %s" % screen.get_node("UnlockLabel").text)


func _fail(message: String) -> void:
	_failures.append("FAIL: %s" % message)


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


func _finish() -> void:
	Run.dismiss_result()
	_restore_meta()
	if _failures.is_empty():
		print("SMOKE BOSS PASS")
		get_tree().quit(0)
		return
	for line: String in _failures:
		print(line)
	get_tree().quit(1)
