extends Node

## C9：标题/营地商店/HUD 契约/暂停/设置/路线/孤儿。

var _failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run()


func _run() -> void:
	_assert_boot()
	await _assert_hub_shop()
	_assert_hud_contract()
	await _assert_pause()
	await _assert_abandon_banks()
	_assert_settings()
	await _assert_route()
	await _assert_idle_orphans()
	_finish()


func _assert_boot() -> void:
	var boot := (load("res://scenes/boot/boot.tscn") as PackedScene).instantiate()
	add_child(boot)
	## smoke-loop 不在此测；节点存在。
	await get_tree().process_frame
	var ui := boot.get_node_or_null("TitleLayer/BootUI")
	if ui == null:
		_fail("boot BootUI missing")
	else:
		if ui.get_node_or_null("GameTitle") == null:
			_fail("boot title missing")
		if ui.get_node_or_null("MainMenu") == null:
			_fail("boot menu missing")
	## 源码仍含 BOOT OK 与 smoke-loop。
	var src := FileAccess.get_file_as_string("res://scenes/boot/boot.gd")
	if not src.contains("BOOT OK") or not src.contains("smoke-loop"):
		_fail("boot lost BOOT OK / smoke-loop")
	if not src.contains("调试 Boss") and not src.contains("debug_start_floor"):
		_fail("boot lost debug boss")
	boot.queue_free()
	print("BOOT_UI ok")


func _assert_hub_shop() -> void:
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await get_tree().process_frame
	hub._open_shop("weapon")
	await get_tree().process_frame
	var list := hub.get_node("UI/ShopPanel").find_child("List", true, false) as VBoxContainer
	if list == null or list.get_child_count() < 1:
		_fail("hub shop empty")
	## 超长列表必须在 Scroll 内，禁止撑破面板
	if list.get_parent() != null and not (list.get_parent() is ScrollContainer):
		_fail("hub shop List not scrolled")
	## 行卡结构：Label 显示中文名，Button 仅价格胶囊。
	var found_cn := false
	for row in list.get_children():
		var blob := ""
		for n in row.find_children("*", "", true, false):
			if n is Label:
				blob += str((n as Label).text)
			elif n is BaseButton:
				blob += str((n as BaseButton).text)
		if blob.contains("双匕") or blob.contains("巨斧") or blob.contains("徽记"):
			found_cn = true
		if blob.contains("150") or blob.contains("300") or blob.contains("徽记"):
			pass
	if not found_cn:
		_fail("hub shop missing Chinese names")
	hub._close_shop()
	hub.queue_free()
	print("HUB_SHOP ok")


func _assert_hud_contract() -> void:
	Run.end_run()
	Run.start_run(11)
	Run.floor = 3
	Run.sigils = 4
	Run.resolve = 40
	Run.might = 3
	Run.vigor = 1
	var body := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	body.position = Vector2(40, 40)
	body.add_to_group("run_player")
	add_child(body)
	body.might = Run.might
	body.max_hp = body.config.max_hp_for_vigor(Run.vigor)
	body.hp = 80.0
	Run.grant_skill("sk_guard", 0)
	Run.skill_cd_frames[0] = 120
	Run.grant_skill("sk_shot", 1)
	Run.skill_cd_frames[1] = 60
	var hud := HudView.new()
	add_child(hud)
	hud.refresh()
	if hud.get_node("HpLabel").text != "80/270":
		_fail("hud hp %s" % hud.get_node("HpLabel").text)
	if hud.get_node("ResolveLabel").text != "40/100":
		_fail("hud resolve %s" % hud.get_node("ResolveLabel").text)
	if hud.get_node("SigilLabel").text != "4":
		_fail("hud sigils %s" % hud.get_node("SigilLabel").text)
	if hud.get_node("Skill0Label").text != "2.0" or hud.get_node("Skill1Label").text != "1.0":
		_fail("hud skill cd")
	var map_text := str(hud.get_node("MapLabel").text)
	if not map_text.begins_with("B1"):
		_fail("hud map %s" % map_text)
	hud.queue_free()
	body.queue_free()
	Run.end_run()
	print("HUD_CONTRACT ok")


func _assert_pause() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	var pause := run.get_node_or_null("PauseMenu") as PauseMenu
	if pause == null:
		_fail("pause menu missing")
		run.queue_free()
		Run.end_run()
		return
	pause.open_menu()
	if not get_tree().paused:
		_fail("pause did not pause tree")
	## 奖励打开时不得叠加。
	Run.reward_open = true
	pause.close_menu()
	pause.open_menu()
	if pause.open:
		_fail("pause opened over reward")
	Run.reward_open = false
	pause.open_menu()
	pause.close_menu()
	if get_tree().paused:
		_fail("pause resume left tree paused")
	## 放弃回营地：不在此真切场景以免打乱；检查 API。
	if not pause.has_method("toggle"):
		_fail("pause toggle missing")
	run.queue_free()
	Run.end_run()


func _assert_abandon_banks() -> void:
	## P0：放弃本局须入账徽记（与败北一致）。
	Meta.wipe_memory()
	var before: int = Meta.sigil
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(9)
	Run.sigils = 37
	Run.abandon_run()
	if Meta.sigil < before + 37:
		_fail("abandon did not bank sigils meta=%d before=%d" % [Meta.sigil, before])
	if Run.active:
		_fail("abandon left Run.active")
	print("ABANDON_BANK ok meta=%d" % Meta.sigil)
	get_tree().paused = false
	print("PAUSE ok")


func _assert_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	var slider := panel.get_node_or_null("MasterSlider") as HSlider
	if slider == null:
		_fail("settings master slider missing")
	else:
		slider.value = 0.5
	panel.queue_free()
	print("SETTINGS ok")


func _assert_route() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(42)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	var next_opts: Array = Run.current_door_options()
	if next_opts.size() < 2:
		_fail("route doors <2")
	else:
		var want := str((next_opts[1] as Dictionary)["type"])
		Run.request_next_floor()
		await get_tree().process_frame
		var picker := get_tree().get_first_node_in_group("route_picker") as RoutePicker
		if picker == null:
			_fail("route picker missing")
		else:
			picker.pick(1)
			await Run.wait_until_idle()
			if str(Run.current_room.get("type", "")) != want:
				_fail("route pick2 type %s want %s" % [Run.current_room.get("type", ""), want])
	await Run.wait_until_idle()
	await get_tree().physics_frame
	run.queue_free()
	await get_tree().process_frame
	Run.end_run()
	get_tree().paused = false
	print("ROUTE ok")


func _assert_idle_orphans() -> void:
	Run.end_run()
	Run.auto_reward = false
	Run.start_run(3)
	var run := (load("res://scenes/run/run.tscn") as PackedScene).instantiate()
	add_child(run)
	await Run.wait_until_idle()
	var before := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for _i in 300:
		await get_tree().physics_frame
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - before)
	print("ORPHANS %d" % orphans)
	if orphans != 0:
		_fail("orphans %d" % orphans)
	run.queue_free()
	Run.end_run()


func _fail(message: String) -> void:
	_failures.append(message)
	push_error(message)


func _finish() -> void:
	get_tree().paused = false
	if _failures.is_empty():
		print("SMOKE UI PASS")
		get_tree().quit(0)
	else:
		print("SMOKE UI FAIL")
		for m in _failures:
			print(" - %s" % m)
		get_tree().quit(1)
