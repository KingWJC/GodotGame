class_name State
extends Node

var machine: StateMachine


func enter() -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func player() -> CharacterBody2D:
	return machine.player
