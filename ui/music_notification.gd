class_name MusicNotification
extends Control
## Sliding "Now Playing" banner with track title, artist, and album art.

signal finished

var track_title: String = ""
var track_artist: String = ""
var album_art: Texture2D

var display_time: float = 3.0
var fade_in_time: float = 0.4
var fade_out_time: float = 0.6
var slide_distance: float = 15.0

var box_width: float = 160.0
var box_height: float = 30.0
var padding: float = 6.0
var margin_y: float = 20.0
var art_size: float = 24.0
var art_padding: float = 5.0

var bg_texture: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Explicit size so _draw() works
	custom_minimum_size = Vector2(box_width, box_height)
	size = Vector2(box_width, box_height)

	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.1, 0.1, 0.1, 0.0))
	gradient.set_color(1, Color(0.1, 0.1, 0.1, 0.85))

	bg_texture = GradientTexture2D.new()
	bg_texture.gradient = gradient
	bg_texture.width = int(box_width)
	bg_texture.height = int(box_height)
	bg_texture.fill_from = Vector2(0, 0)
	bg_texture.fill_to = Vector2(1, 0)

	# Get the project viewport size (not window size)
	var vp_w : float = ProjectSettings.get_setting("display/window/size/viewport_width", 640)

	# Start off-screen right
	position = Vector2(vp_w + slide_distance, margin_y)
	modulate.a = 0.0

	var visible_x := vp_w - box_width

	var tween := create_tween()
	# Slide in
	tween.tween_property(self, "modulate:a", 1.0, fade_in_time)
	tween.parallel().tween_property(self, "position:x", visible_x, fade_in_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	# Hold
	tween.tween_interval(display_time)
	# Slide out
	tween.tween_property(self, "modulate:a", 0.0, fade_out_time)
	tween.parallel().tween_property(self, "position:x", vp_w + slide_distance, fade_out_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func(): finished.emit())

	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font

	# Background gradient
	if bg_texture:
		draw_texture(bg_texture, Vector2.ZERO)

	var text_right := box_width - padding
	if album_art:
		text_right = box_width - art_size - art_padding * 2

	# Title
	draw_string(font, Vector2(padding, padding + 9), track_title, HORIZONTAL_ALIGNMENT_LEFT, text_right - padding, 9, Color.WHITE)

	# Artist
	if track_artist:
		draw_string(font, Vector2(padding, padding + 20), track_artist, HORIZONTAL_ALIGNMENT_LEFT, text_right - padding, 7, Color(0.6, 0.6, 0.6))

	# Album art
	if album_art:
		var art_x := box_width - art_size - art_padding
		var art_y := (box_height - art_size) / 2
		draw_texture_rect(album_art, Rect2(art_x, art_y, art_size, art_size), false)
