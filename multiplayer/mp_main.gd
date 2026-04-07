extends Node
## Main multiplayer scene — handles level swapping.

@onready var level: Node = $Level


func _ready() -> void:
	var gmp : Node = get_node("/root/GlobalMP")
	gmp.change_level_to.connect(_on_change_level)
	_on_change_level("res://multiplayer/mp_menu.tscn")


func _on_change_level(new_level_path: String) -> void:
	for child in level.get_children():
		child.queue_free()

	var new_level_resource : Resource = load(new_level_path)
	if new_level_resource:
		var new_level : Node = new_level_resource.instantiate()
		level.add_child(new_level)
