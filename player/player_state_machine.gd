class_name PlayerStateMachine
extends Node
## Node-based FSM brain. Add as child of the player, with state nodes as children.
## Each child node must extend PlayerState.

@export var initial_state: NodePath

var current_state: PlayerState
var states: Dictionary = {}
var player: CharacterBody2D


func _ready() -> void:
	player = get_parent() as CharacterBody2D
	assert(player, "PlayerStateMachine must be a child of the player CharacterBody2D")

	for child in get_children():
		if child is PlayerState:
			var state_node: PlayerState = child as PlayerState
			states[child.name] = state_node
			state_node.player = player
			state_node.state_machine = self

	if initial_state:
		current_state = get_node(initial_state) as PlayerState
	else:
		current_state = states.get("Idle") as PlayerState

	if current_state:
		player.current_state_name = current_state.name
		current_state.enter()


func process_state(delta: float) -> void:
	if current_state:
		current_state.physics(delta)


func transition(state_name: String) -> void:
	var new_state: PlayerState = states.get(state_name) as PlayerState
	if not new_state:
		push_warning("PlayerStateMachine: No state named '%s'" % state_name)
		return
	if current_state:
		current_state.exit()

	current_state = new_state
	player.current_state_name = state_name
	current_state.enter()
