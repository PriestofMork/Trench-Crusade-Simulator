class_name MenuStyle
extends RefCounted
## Brief 025: the main menu's look. The owner's art is in assets/ui/menu/.
## Everything that has no art yet uses the one temporary text style below:
## cream with a thick grey outline, salmon when hovered or focused, in the
## default font. Swap it here for real art later.

const ART_FOLDER: String = "res://assets/ui/menu/"
const CREAM: Color = Color("#ECE9DF")
const OUTLINE: Color = Color("#8A8A8A")
const SALMON: Color = Color("#FFA59A")


## The menu picture `file` (in ART_FOLDER).
static func art(file: String) -> Texture2D:
	return load(ART_FOLDER.path_join(file)) as Texture2D


## A button in the temporary style.
static func button(text: String, node_name: String, font_size: int = 22) -> Button:
	var result: Button = Button.new()
	result.text = text
	result.name = node_name
	result.flat = true
	result.focus_mode = Control.FOCUS_ALL
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_constant_override("outline_size", maxi(4, font_size / 4))
	result.add_theme_color_override("font_outline_color", OUTLINE)
	result.add_theme_color_override("font_color", CREAM)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, SALMON)
	_no_boxes(result)
	result.mouse_entered.connect(result.grab_focus)
	return result


## A heading in the temporary style.
static func heading(text: String, font_size: int = 28) -> Label:
	var result: Label = Label.new()
	result.text = text
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_constant_override("outline_size", maxi(4, font_size / 4))
	result.add_theme_color_override("font_outline_color", OUTLINE)
	result.add_theme_color_override("font_color", CREAM)
	return result


## The picture button `art_name` (.png, and _hover.png when lit).
static func art_button(art_name: String, node_name: String) -> MenuArtButton:
	var result: MenuArtButton = MenuArtButton.new(art(art_name + ".png"), art(art_name + "_hover.png"))
	result.name = node_name
	_no_boxes(result)
	result.mouse_entered.connect(result.grab_focus)
	return result


## The picture `art_name`.png as a heading (a menu page's name).
static func art_heading(art_name: String) -> TextureRect:
	var picture: Texture2D = art(art_name + ".png")
	var result: TextureRect = TextureRect.new()
	result.texture = picture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = picture.get_size() * MenuArtButton.ART_SCALE
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func _no_boxes(control: Control) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		control.add_theme_stylebox_override(state, StyleBoxEmpty.new())
