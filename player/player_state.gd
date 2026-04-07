class_name PlayerState
extends Node
## Base class for all player FSM states.
## Each state is a child node of the PlayerStateMachine.

var player: CharacterBody2D
var state_machine: PlayerStateMachine


## Called when this state becomes active.
func enter() -> void:
	pass


## Called when this state is exited.
func exit() -> void:
	pass


## Called every physics frame while this state is active.
func physics(delta: float) -> void:
	pass
