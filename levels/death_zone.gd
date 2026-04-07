extends Area2D
## Placeable death zone. Kills the player on contact.
## Add a CollisionShape2D child to define the area.

@export var kill_message := ""


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 2
	monitoring = true


func _physics_process(_delta: float) -> void:
	for body in get_overlapping_bodies():
		if body.has_method("die"):
			body.die()
			return
