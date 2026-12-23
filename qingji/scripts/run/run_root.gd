extends Node2D

var _pause: PauseMenu


func _ready() -> void:
	## 首房 BGM 由 enter_floor → change_room → _cue_room_bgm 决定；此处仅占位兜底。
	preload("res://scripts/audio/audio_manager.gd").cue_bgm_key("r1_combat")
	$RoomHost.add_to_group("room_host")
	$Player.add_to_group("run_player")
	$UI/Fade.add_to_group("fade_overlay")
	$UI/ContinueButton.add_to_group("continue_door")
	$UI/ContinueButton.pressed.connect(_on_continue)
	var UiTheme = load("res://scripts/ui/ui_theme.gd")
	UiTheme.apply_to_canvas_layer($UI)
	if $UI.get_node_or_null("Vignette") == null:
		var vignette := (load("res://scripts/ui/vignette.gd") as GDScript).new() as ColorRect
		vignette.name = "Vignette"
		$UI.add_child(vignette)
		$UI.move_child(vignette, 0)
	_pause = PauseMenu.new()
	_pause.name = "PauseMenu"
	add_child(_pause)
	if Run.region_graph.is_empty():
		Run.start_run(1)
	Run.auto_reward = true
	var start_floor := Run.floor if Run.floor > 0 else 1
	if Run.debug_start_floor > 0:
		start_floor = Run.debug_start_floor
		Run.debug_start_floor = 0
	await Run.enter_floor(start_floor, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if Run.reward_open or Run.route_open:
			return
		if _pause != null:
			_pause.toggle()
			get_viewport().set_input_as_handled()


func _on_continue() -> void:
	## 玩家继续：弹出选门；自动化仍可直接调 Run.continue_to_next_floor()（出度第 0 边）。
	await Run.request_next_floor()
