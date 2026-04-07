extends CanvasLayer
## Level-up card selection screen. Pauses the game, shows 3 cards, player picks one.
## Supports keyboard, gamepad, and mouse.

signal card_selected(card_id: String, player: CharacterBody2D)

var _panel: Control
var _cards: Array = []  # Array of card data dicts
var _card_nodes: Array[Control] = []
var _selected_index := 0
var _player: CharacterBody2D
var _active := false

var _vp_w := 640.0
var _vp_h := 360.0

const CARD_WIDTH := 160.0
const CARD_HEIGHT := 130.0
const CARD_SPACING := 12.0


func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp_w = ProjectSettings.get_setting("display/window/size/viewport_width", 640)
	_vp_h = ProjectSettings.get_setting("display/window/size/viewport_height", 360)


func show_cards(cards: Array, player: CharacterBody2D) -> void:
	_cards = cards
	_player = player
	_selected_index = 0
	_active = true
	get_tree().paused = true
	_build_ui()


func _build_ui() -> void:
	if _panel:
		_panel.queue_free()
	_card_nodes.clear()

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_panel)

	# Dim background — deep dark
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.01, 0.03, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(dim)
	var dim_tw := _panel.create_tween()
	dim_tw.tween_property(dim, "color:a", 0.8, 0.3)

	# Scanlines over the card screen
	for y in range(0, int(_vp_h), 3):
		var scanline := ColorRect.new()
		scanline.position = Vector2(0, y)
		scanline.size = Vector2(_vp_w, 1)
		scanline.color = Color(0, 0, 0, 0.06)
		scanline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(scanline)

	# Accent lines — top and bottom
	var line_top := ColorRect.new()
	line_top.position = Vector2(0, _vp_h * 0.1)
	line_top.size = Vector2(0, 1)
	line_top.color = Color(1, 0.9, 0.2, 0.4)
	line_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(line_top)
	var ltw := _panel.create_tween()
	ltw.tween_property(line_top, "size:x", _vp_w, 0.25).set_ease(Tween.EASE_OUT)

	var line_bot := ColorRect.new()
	line_bot.position = Vector2(0, _vp_h * 0.88)
	line_bot.size = Vector2(0, 1)
	line_bot.color = Color(1, 0.9, 0.2, 0.4)
	line_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(line_bot)
	var lbw := _panel.create_tween()
	lbw.tween_property(line_bot, "size:x", _vp_w, 0.25).set_ease(Tween.EASE_OUT)

	# Title — glitch in
	var title := Label.new()
	title.text = ">> LEVEL UP <<"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, _vp_h * 0.13)
	title.size = Vector2(_vp_w, 20)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.modulate.a = 0.0
	_panel.add_child(title)
	var ttw := _panel.create_tween()
	ttw.tween_property(title, "modulate:a", 1.0, 0.15).set_delay(0.1)

	# Subtitle
	var subtitle := Label.new()
	subtitle.text = "// SELECT AN UPGRADE //"
	subtitle.add_theme_font_size_override("font_size", 6)
	subtitle.add_theme_color_override("font_color", Color(0, 0.8, 0.6, 0.5))
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.position = Vector2(0, _vp_h * 0.13 + 18)
	subtitle.size = Vector2(_vp_w, 10)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(subtitle)

	# Cards
	var total_width := _cards.size() * CARD_WIDTH + (_cards.size() - 1) * CARD_SPACING
	var start_x := (_vp_w - total_width) * 0.5
	var card_y := _vp_h * 0.32

	for i in _cards.size():
		var card_data : Dictionary = _cards[i]
		var card_node := _create_card(card_data, i)
		var target_x : float = start_x + i * (CARD_WIDTH + CARD_SPACING)
		card_node.position = Vector2(target_x, card_y + 30)  # Start below
		card_node.modulate.a = 0.0
		_panel.add_child(card_node)
		_card_nodes.append(card_node)
		# Stagger entrance
		var ctw := card_node.create_tween()
		ctw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		ctw.tween_property(card_node, "position:y", card_y, 0.25).set_delay(0.15 + i * 0.08)
		ctw.parallel().tween_property(card_node, "modulate:a", 1.0, 0.15).set_delay(0.15 + i * 0.08)

	_update_selection()


func _create_card(data: Dictionary, index: int) -> Control:
	var card := Control.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.process_mode = Node.PROCESS_MODE_ALWAYS

	# Click handler
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_select_card(index)
	)

	# Dark background
	var bg := ColorRect.new()
	bg.position = Vector2.ZERO
	bg.size = Vector2(CARD_WIDTH, CARD_HEIGHT)
	bg.color = Color(0.02, 0.04, 0.03, 0.92)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)

	var rarity : int = data.get("rarity", UpgradeRegistry.Rarity.COMMON)
	var rarity_color : Color = UpgradeRegistry.RARITY_COLORS.get(rarity, Color.GRAY)

	# Neon border
	var border_line := Line2D.new()
	border_line.points = PackedVector2Array([
		Vector2.ZERO, Vector2(CARD_WIDTH, 0),
		Vector2(CARD_WIDTH, CARD_HEIGHT), Vector2(0, CARD_HEIGHT), Vector2.ZERO
	])
	border_line.width = 1.0
	border_line.default_color = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.4)
	border_line.name = "Border"
	card.add_child(border_line)

	# Corner accents (like StyledButton)
	var c := 4.0
	var ac := Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.6)
	for corner in [Vector2(0, 0), Vector2(CARD_WIDTH, 0), Vector2(0, CARD_HEIGHT), Vector2(CARD_WIDTH, CARD_HEIGHT)]:
		var dx := 1.0 if corner.x == 0 else -1.0
		var dy := 1.0 if corner.y == 0 else -1.0
		var corner_line := Line2D.new()
		corner_line.points = PackedVector2Array([corner + Vector2(dx * c, 0), corner, corner + Vector2(0, dy * c)])
		corner_line.width = 1.0
		corner_line.default_color = ac
		card.add_child(corner_line)
	var stripe := ColorRect.new()
	stripe.position = Vector2(0, 0)
	stripe.size = Vector2(CARD_WIDTH, 3)
	stripe.color = rarity_color
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stripe)

	# Category label
	var cat : int = data.get("category", UpgradeRegistry.Category.PASSIVE)
	var cat_label := _make_card_label(UpgradeRegistry.CATEGORY_LABELS.get(cat, "???"), 5, Color(0.5, 0.5, 0.5, 0.5), 8)
	card.add_child(cat_label)

	var name_label := _make_card_label(data.get("name", "???"), 8, rarity_color, 35)
	card.add_child(name_label)

	var desc_label := _make_card_label(data.get("desc", ""), 6, Color(0.8, 0.8, 0.8, 0.7), 55)
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_label.size.y = 40
	card.add_child(desc_label)

	var rarity_names := {
		UpgradeRegistry.Rarity.COMMON: "COMMON",
		UpgradeRegistry.Rarity.UNCOMMON: "UNCOMMON",
		UpgradeRegistry.Rarity.RARE: "RARE",
	}
	var rarity_label := _make_card_label(rarity_names.get(rarity, ""), 5, Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.4), CARD_HEIGHT - 16)
	rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rarity_label)

	return card


func _input(event: InputEvent) -> void:
	if not _active:
		return

	# Navigate cards
	if event.is_action_pressed("move_left") or event.is_action_pressed("ui_left"):
		_selected_index = maxi(_selected_index - 1, 0)
		_update_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("ui_right"):
		_selected_index = mini(_selected_index + 1, _card_nodes.size() - 1)
		_update_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
		_select_card(_selected_index)
		get_viewport().set_input_as_handled()


func _make_card_label(text: String, font_size: int, color: Color, y_pos: float) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.anchor_left = 0
	lbl.anchor_right = 0
	lbl.anchor_top = 0
	lbl.anchor_bottom = 0
	lbl.position = Vector2(4, y_pos)
	lbl.size = Vector2(CARD_WIDTH - 8, 14)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _update_selection() -> void:
	for i in _card_nodes.size():
		var card := _card_nodes[i]
		var is_selected := (i == _selected_index)

		# Scale selected card up (from center via pivot)
		card.pivot_offset = Vector2(CARD_WIDTH * 0.5, CARD_HEIGHT * 0.5)
		card.scale = Vector2(1.08, 1.08) if is_selected else Vector2(1.0, 1.0)

		# Border color
		var border := card.get_node_or_null("Border")
		if border:
			border.queue_redraw()

		# Dim unselected
		card.modulate = Color.WHITE if is_selected else Color(0.6, 0.6, 0.6, 0.8)


func _select_card(index: int) -> void:
	if index < 0 or index >= _cards.size():
		return

	var card_data : Dictionary = _cards[index]
	var card_id : String = card_data.get("id", "")

	# Apply the upgrade
	UpgradeRegistry.apply_card(card_id, _player)

	# Juice — flash the selected card, then dismiss
	var selected_card := _card_nodes[index]
	selected_card.modulate = Color(2, 2, 2)

	# Fade out unselected cards
	for i in _card_nodes.size():
		if i != index:
			var fade_tw := _card_nodes[i].create_tween()
			fade_tw.tween_property(_card_nodes[i], "modulate:a", 0.0, 0.15)

	# Selected card pops then dismisses
	var sel_tw := selected_card.create_tween()
	sel_tw.tween_property(selected_card, "scale", Vector2(1.15, 1.15), 0.08)
	sel_tw.tween_property(selected_card, "modulate:a", 0.0, 0.15)
	sel_tw.tween_callback(func():
		_active = false
		get_tree().paused = false
		card_selected.emit(card_id, _player)
		if _panel:
			_panel.queue_free()
			_panel = null
	)
