class_name WeaponPickup
extends Area2D
## Weapon pickup on a platform. Player walks into it to collect.
## Replaces secondary weapon slot.

@export var type: RPS.WeaponType = RPS.WeaponType.ROCK

var _icon: RPSIcon
var _base: Polygon2D
var _bob_offset := 0.0
var _collected := false

const ICON_OFFSET := Vector2(0, -14)
const BOB_SPEED := 3.0
const BOB_AMOUNT := 2.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1  # Player layer

	# Pickup collision
	var shape := CircleShape2D.new()
	shape.radius = 8.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	# Base marker on platform — small colored bar
	_base = Polygon2D.new()
	_base.polygon = PackedVector2Array([
		Vector2(-6, -2), Vector2(6, -2), Vector2(6, 2), Vector2(-6, 2)
	])
	_base.color = RPS.get_color(type)
	_base.color.a = 0.6
	add_child(_base)

	# Floating icon above
	_icon = RPSIcon.new()
	_icon.type = type
	_icon.icon_size = 6.0
	_icon.position = ICON_OFFSET
	add_child(_icon)

	_bob_offset = randf_range(0, TAU)

	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	# Gentle bob
	_icon.position.y = ICON_OFFSET.y + sin(Time.get_ticks_msec() * 0.001 * BOB_SPEED + _bob_offset) * BOB_AMOUNT


func _on_body_entered(body: Node2D) -> void:
	_try_collect(body)


func _on_area_entered(area: Area2D) -> void:
	_try_collect(area)


func _try_collect(node: Node) -> void:
	if _collected:
		return
	# Check if it's a player (has weapon_manager)
	var wm := node.get_node_or_null("WeaponManager") as WeaponManager
	if not wm:
		# Try parent (if collision is on player's child)
		if node.get_parent():
			wm = node.get_parent().get_node_or_null("WeaponManager") as WeaponManager
	if not wm:
		return

	_collected = true
	wm.pickup(type)

	# Juice — brief freeze + shake
	Juice.hitstop(get_tree(), 0.04)
	Juice.shake(get_tree(), 3.0)

	# Collect VFX — pop upward
	var color := RPS.get_color(type)
	var parent := get_parent()
	for i in 6:
		var p := Polygon2D.new()
		var s := randf_range(1, 3)
		p.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.5, s * 0.3), Vector2(s * 0.5, s * 0.3)])
		p.color = color.lerp(Color.WHITE, 0.3)
		p.global_position = global_position + Vector2(randf_range(-4, 4), randf_range(-8, 0))
		p.z_index = 5
		parent.add_child(p)
		var dir := Vector2(randf_range(-0.5, 0.5), -1).normalized()
		var life := randf_range(0.2, 0.4)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + dir * 60 * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, life * 0.7).set_delay(life * 0.3)
		tw.chain().tween_callback(p.queue_free)

	queue_free()
