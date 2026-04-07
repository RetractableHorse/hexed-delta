class_name MovePickup
extends Area2D
## Movement upgrade pickup dropped by enemies.
## Walks into it → adds to player's 3 move upgrade slots.

var type: MoveUpgrades.Type = MoveUpgrades.Type.DASH
var _label: Label
var _body: Polygon2D
var _collected := false
var _bob_offset := 0.0

const BOB_SPEED := 4.0
const BOB_AMOUNT := 3.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1  # Detect player

	var shape := CircleShape2D.new()
	shape.radius = 8.0
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	var color: Color = MoveUpgrades.COLORS.get(type, Color.WHITE)

	# Arrow-shaped body pointing up
	_body = Polygon2D.new()
	_body.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(5, 0), Vector2(3, 0),
		Vector2(3, 5), Vector2(-3, 5), Vector2(-3, 0), Vector2(-5, 0)
	])
	_body.color = color
	add_child(_body)

	# Outline
	var outline := Line2D.new()
	var pts := _body.polygon.duplicate()
	pts.append(pts[0])
	outline.points = pts
	outline.width = 1.0
	outline.default_color = color.lightened(0.4)
	add_child(outline)

	# Name label above
	_label = Label.new()
	_label.text = MoveUpgrades.NAMES.get(type, "???")
	_label.add_theme_font_size_override("font_size", 6)
	_label.add_theme_color_override("font_color", color)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-30, -20)
	_label.size = Vector2(60, 10)
	add_child(_label)

	_bob_offset = randf_range(0, TAU)
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	_body.position.y = sin(Time.get_ticks_msec() * 0.001 * BOB_SPEED + _bob_offset) * BOB_AMOUNT


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	var mu: Node = body.get("move_upgrades")
	if not mu or not mu.has_method("add"):
		return

	_collected = true
	mu.add(type)

	# Juice — brief freeze + shake
	Juice.hitstop(get_tree(), 0.04)
	Juice.shake(get_tree(), 3.0)

	# Collect VFX
	var color: Color = MoveUpgrades.COLORS.get(type, Color.WHITE)
	var parent := get_parent()
	for i in 8:
		var p := Polygon2D.new()
		var s := randf_range(1, 3)
		p.polygon = PackedVector2Array([Vector2(0, -s), Vector2(-s * 0.5, s * 0.3), Vector2(s * 0.5, s * 0.3)])
		p.color = color.lerp(Color.WHITE, 0.3)
		p.global_position = global_position + Vector2(randf_range(-4, 4), randf_range(-6, 0))
		p.z_index = 5
		parent.add_child(p)
		var dir := Vector2(randf_range(-0.5, 0.5), -1).normalized()
		var life := randf_range(0.2, 0.4)
		var tw := p.create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", p.position + dir * 80 * life, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "modulate:a", 0.0, life * 0.7).set_delay(life * 0.3)
		tw.chain().tween_callback(p.queue_free)

	queue_free()
