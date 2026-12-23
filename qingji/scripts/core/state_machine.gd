class_name StateMachine
extends Node

var player: CharacterBody2D
var current: State

var _pending: StringName = &""
var _pending_immediate: bool = false


func _ready() -> void:
	player = get_parent() as PlayerController
	for child: Node in get_children():
		if child is State:
			(child as State).machine = self
	current = get_node("Idle") as State
	if current != null:
		current.enter()


func transition(state_name: StringName, immediate: bool = false) -> void:
	_pending = state_name
	_pending_immediate = immediate


func _physics_process(delta: float) -> void:
	if player == null or current == null:
		return
	player.tick_dash_recharge()
	player.tick_invuln()
	_apply_pending()
	current.physics_update(delta)
	if _pending_immediate and _pending != &"":
		_pending_immediate = false
		_apply_pending()
		if current != null:
			current.physics_update(delta)


func _apply_pending() -> void:
	if _pending == &"":
		return
	var next := get_node_or_null(NodePath(str(_pending))) as State
	_pending = &""
	if next == null or next == current:
		return
	if current != null:
		current.exit()
	current = next
	current.enter()
