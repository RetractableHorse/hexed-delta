extends Node
## Manages stage progression. Every STAGE_DURATION seconds, advances to a new stage
## with a dramatic color shift and title announcement.

const STAGE_DURATION := 30.0  # Seconds per stage

# Palettes per stage — [background, platform_fill, border, player_body, player_outline]
# Each is wildly different to feel like a new place
const STAGE_PALETTES := [
	# Stage 1: Teal machine
	[Color(0.04, 0.04, 0.08), Color(0.1, 0.16, 0.22), Color(0, 0.8, 0.6, 0.3), Color(0, 0.9, 0.8), Color(0.4, 1, 0.95)],
	# Stage 2: Crimson corruption
	[Color(0.08, 0.02, 0.02), Color(0.25, 0.06, 0.06), Color(1, 0.2, 0.15, 0.4), Color(1, 0.2, 0.1), Color(1, 0.5, 0.3)],
	# Stage 3: Ultraviolet
	[Color(0.04, 0.02, 0.1), Color(0.12, 0.06, 0.25), Color(0.6, 0.2, 1, 0.4), Color(0.7, 0.2, 1), Color(0.9, 0.5, 1)],
	# Stage 4: Toxic green
	[Color(0.02, 0.06, 0.02), Color(0.06, 0.2, 0.06), Color(0.3, 1, 0.1, 0.3), Color(0.2, 1, 0.1), Color(0.5, 1, 0.4)],
	# Stage 5: Molten amber
	[Color(0.08, 0.04, 0.01), Color(0.25, 0.12, 0.04), Color(1, 0.6, 0.1, 0.4), Color(1, 0.7, 0.1), Color(1, 0.9, 0.4)],
	# Stage 6: Ice blue
	[Color(0.02, 0.04, 0.1), Color(0.06, 0.12, 0.25), Color(0.2, 0.6, 1, 0.4), Color(0.2, 0.6, 1), Color(0.5, 0.8, 1)],
	# Stage 7: Hot pink
	[Color(0.08, 0.02, 0.06), Color(0.22, 0.06, 0.16), Color(1, 0.2, 0.6, 0.4), Color(1, 0.15, 0.5), Color(1, 0.5, 0.75)],
	# Stage 8: Ghost white
	[Color(0.06, 0.06, 0.08), Color(0.15, 0.15, 0.18), Color(0.7, 0.7, 0.8, 0.3), Color(0.85, 0.85, 0.9), Color(1, 1, 1)],
	# Stage 9: Acid yellow
	[Color(0.06, 0.06, 0.01), Color(0.18, 0.18, 0.04), Color(0.9, 0.9, 0.1, 0.4), Color(0.9, 0.9, 0), Color(1, 1, 0.5)],
	# Stage 10: Deep void
	[Color(0.01, 0.01, 0.03), Color(0.04, 0.04, 0.1), Color(0.3, 0.1, 0.5, 0.3), Color(0.4, 0.1, 0.6), Color(0.6, 0.3, 0.9)],
]

var current_stage := 0
var stage_timer := 0.0
var background: ColorRect
var player_body: Polygon2D
var player_outline: Line2D
var platform_spawner: Node

signal stage_changed(stage_num: int, stage_name: String)


func setup(bg: ColorRect, p_body: Polygon2D, p_outline: Line2D, spawner: Node) -> void:
	background = bg
	player_body = p_body
	player_outline = p_outline
	platform_spawner = spawner
	_apply_palette(0)


func update(delta: float) -> void:
	stage_timer += delta
	if stage_timer >= STAGE_DURATION:
		stage_timer -= STAGE_DURATION
		current_stage += 1
		_transition_stage()


func _transition_stage() -> void:
	var palette_idx := current_stage % STAGE_PALETTES.size()
	var stage_name_idx := current_stage % StageNames.NAMES.size()
	var stage_name : String = StageNames.NAMES[stage_name_idx]

	_animate_palette(palette_idx)
	stage_changed.emit(current_stage + 1, stage_name)


func _apply_palette(idx: int) -> void:
	var p : Array = STAGE_PALETTES[idx % STAGE_PALETTES.size()]
	if background:
		background.color = p[0]
	if platform_spawner:
		platform_spawner.current_plat_color = p[1]
		platform_spawner.current_border_color = p[2]
	if player_body:
		player_body.color = p[3]
	if player_outline:
		player_outline.default_color = p[4]


func _animate_palette(idx: int) -> void:
	var p : Array = STAGE_PALETTES[idx % STAGE_PALETTES.size()]

	# Animate background
	if background:
		var tw := background.create_tween()
		tw.tween_property(background, "color", p[0], 1.0).set_ease(Tween.EASE_IN_OUT)

	# Animate player colors
	if player_body:
		var tw := player_body.create_tween()
		tw.tween_property(player_body, "color", p[3], 0.5).set_ease(Tween.EASE_OUT)
	if player_outline:
		var tw := player_outline.create_tween()
		tw.tween_property(player_outline, "default_color", p[4], 0.5).set_ease(Tween.EASE_OUT)

	# Update spawner colors (new platforms use new colors immediately)
	if platform_spawner:
		platform_spawner.current_plat_color = p[1]
		platform_spawner.current_border_color = p[2]
		# Transition existing platforms
		for plat in platform_spawner.platforms:
			if not is_instance_valid(plat):
				continue
			var vis := plat.get_node_or_null("Visual") as ColorRect
			if vis:
				var tw := vis.create_tween()
				tw.tween_property(vis, "color", p[1], 1.5)
			var brd := plat.get_node_or_null("Border") as Line2D
			if brd:
				var tw := brd.create_tween()
				tw.tween_property(brd, "default_color", p[2], 1.5)
