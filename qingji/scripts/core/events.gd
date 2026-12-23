extends Node

signal enemy_died(enemy_id: String)
signal room_cleared(floor_index: int)

var kill_count: int = 0


func _ready() -> void:
	if not enemy_died.is_connected(_on_enemy_died):
		enemy_died.connect(_on_enemy_died)


func _on_enemy_died(_enemy_id: String) -> void:
	kill_count += 1
