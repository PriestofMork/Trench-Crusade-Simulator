class_name MenuArtButton
extends Button
## Brief 025: a main-menu button drawn from two pictures. The hover picture
## (also shown on keyboard or controller focus) is wider for its ornaments;
## both are centred on the same point so the word does not move.

## Art pixels to menu units: the art is drawn at this size in the mockup.
const ART_SCALE: float = 0.725

var normal: Texture2D
var hover: Texture2D


func _init(normal_art: Texture2D, hover_art: Texture2D) -> void:
	normal = normal_art
	hover = hover_art
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(maxf(normal.get_width(), hover.get_width()), maxf(normal.get_height(), hover.get_height())) * ART_SCALE
	for signal_name: StringName in [&"mouse_entered", &"mouse_exited", &"focus_entered", &"focus_exited"]:
		connect(signal_name, queue_redraw)


func lit() -> bool:
	return is_hovered() or has_focus()


func _draw() -> void:
	var picture: Texture2D = hover if lit() else normal
	var drawn: Vector2 = picture.get_size() * ART_SCALE
	draw_texture_rect(picture, Rect2((size - drawn) / 2.0, drawn), false)
