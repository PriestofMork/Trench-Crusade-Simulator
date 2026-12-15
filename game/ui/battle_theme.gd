class_name BattleTheme
extends RefCounted
## The battle screen's whole look (brief 026b, ruling 1), built in one place
## so the owner's real art can replace it: panels, buttons, text, tooltips.
## Every panel of the match screen sits under one root (BattleUi) that
## carries this theme; panels pick a variation by name instead of styling
## themselves. Default font only.

## Panels: dark warm brown-black, slightly transparent, thin bronze border.
const PANEL_FILL: Color = Color(0.085, 0.065, 0.05, 0.9)
const BRONZE: Color = Color(0.62, 0.45, 0.24)
const BRONZE_DIM: Color = Color(0.4, 0.3, 0.17)
const BUTTON_FILL: Color = Color(0.2, 0.15, 0.1)
const BUTTON_HOVER: Color = Color(0.3, 0.22, 0.13)
const BUTTON_PRESSED: Color = Color(0.42, 0.3, 0.14)
const TEXT: Color = Color(0.93, 0.89, 0.8)
const KEY_TEXT: Color = Color(0.7, 0.63, 0.5, 0.8)
const FONT_SIZE: int = 16

## Panel variations: "DecisionPanel" (a centre decision, gold border),
## "ConfirmPanel" (the confirmation prompt), "DebugPanel" (overrides),
## "BarPanel" (the slim top bars), "ToastPanel" (messages).
## Button variations: "EndButton" (End activation, highlighted),
## "RowButton" (a list row: roster, deployment list), "SmallButton".
static func make() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font_size = FONT_SIZE

	theme.set_stylebox("panel", "PanelContainer", _panel(BRONZE))
	theme.set_stylebox("panel", "Panel", _panel(BRONZE))
	_variation(theme, "DecisionPanel", "PanelContainer", _panel(UiStyle.GOLD_COLOUR.darkened(0.25), 2))
	_variation(theme, "ConfirmPanel", "PanelContainer", _panel(Color(0.95, 0.55, 0.18), 2))
	_variation(theme, "DebugPanel", "PanelContainer", _panel(Color(0.55, 0.38, 0.7)))
	var bar: StyleBoxFlat = _panel(BRONZE_DIM)
	bar.set_content_margin_all(6)
	_variation(theme, "BarPanel", "PanelContainer", bar)
	var toast: StyleBoxFlat = _panel(BRONZE_DIM)
	toast.bg_color = Color(0.05, 0.04, 0.03, 0.82)
	toast.content_margin_top = 5
	toast.content_margin_bottom = 5
	_variation(theme, "ToastPanel", "PanelContainer", toast)

	for type: String in ["Label", "RichTextLabel"]:
		theme.set_color("font_color" if type == "Label" else "default_color", type, TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", FONT_SIZE)
	theme.set_font_size("bold_font_size", "RichTextLabel", FONT_SIZE)
	theme.set_font_size("italics_font_size", "RichTextLabel", FONT_SIZE)

	_buttons(theme, "Button", BUTTON_FILL, BRONZE)
	_buttons(theme, "OptionButton", BUTTON_FILL, BRONZE)
	theme.set_type_variation("EndButton", "Button")
	_buttons(theme, "EndButton", Color(0.36, 0.24, 0.08), UiStyle.GOLD_COLOUR)
	theme.set_color("font_color", "EndButton", UiStyle.GOLD_COLOUR)
	theme.set_type_variation("RowButton", "Button")
	_buttons(theme, "RowButton", Color(0, 0, 0, 0), Color(0, 0, 0, 0), 4)
	theme.set_type_variation("SmallButton", "Button")
	_buttons(theme, "SmallButton", BUTTON_FILL, BRONZE_DIM, 4)
	theme.set_font_size("font_size", "SmallButton", 14)
	for type: String in ["CheckBox", "CheckButton"]:
		theme.set_color("font_color", type, TEXT)

	var tip: StyleBoxFlat = _panel(BRONZE)
	tip.bg_color = Color(0.06, 0.045, 0.035, 0.97)
	tip.set_content_margin_all(8)
	theme.set_stylebox("panel", "TooltipPanel", tip)
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 15)
	theme.set_stylebox("panel", "PopupMenu", tip)
	return theme


static func _panel(border: Color, width: int = 1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PANEL_FILL
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(10)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 4
	return box


static func _variation(theme: Theme, variation: String, base: String, box: StyleBox) -> void:
	theme.set_type_variation(variation, base)
	theme.set_stylebox("panel", variation, box)


## Framed buttons with clear hover and pressed states; disabled ones faded.
static func _buttons(theme: Theme, type: String, fill: Color, border: Color, margin: int = 8) -> void:
	var looks: Dictionary = {
		"normal": [fill, border], "hover": [fill.lerp(BUTTON_HOVER, 0.8) if fill.a > 0 else Color(1, 1, 1, 0.08), border.lightened(0.25)],
		"pressed": [BUTTON_PRESSED, UiStyle.GOLD_COLOUR], "hover_pressed": [BUTTON_PRESSED.lightened(0.08), UiStyle.GOLD_COLOUR],
		"disabled": [Color(fill.r, fill.g, fill.b, fill.a * 0.45), Color(border.r, border.g, border.b, border.a * 0.35)],
	}
	for state: String in looks:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = looks[state][0]
		box.border_color = looks[state][1]
		box.set_border_width_all(1)
		box.set_corner_radius_all(3)
		box.content_margin_left = margin + 2
		box.content_margin_right = margin + 2
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		theme.set_stylebox(state, type, box)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	theme.set_color("font_color", type, TEXT)
	theme.set_color("font_hover_color", type, Color.WHITE)
	theme.set_color("font_pressed_color", type, UiStyle.GOLD_COLOUR)
	theme.set_color("font_hover_pressed_color", type, UiStyle.GOLD_COLOUR)
	theme.set_color("font_disabled_color", type, Color(TEXT.r, TEXT.g, TEXT.b, 0.35))


## A framed button with its key in small dim text in the corner
## ("Shoot" with "T"). `key` "" shows none.
static func key_button(text: String, key: String, node_name: String) -> Button:
	var button: Button = Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 38)
	var hint: Label = Label.new()
	hint.name = "Key"
	hint.text = key
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", KEY_TEXT)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hint.offset_left = -30
	hint.offset_right = -4
	hint.offset_top = 1
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(hint)
	return button


## The key shown on a key_button().
static func key_of(button: Button) -> String:
	var hint: Label = button.get_node_or_null("Key") as Label
	return hint.text if hint != null else ""


static func set_key(button: Button, key: String) -> void:
	var hint: Label = button.get_node_or_null("Key") as Label
	if hint != null:
		hint.text = key


## A plain framed button in the theme (no per-node look).
static func button(text: String, node_name: String, variation: String = "") -> Button:
	var result: Button = Button.new()
	result.name = node_name
	result.text = text
	result.focus_mode = Control.FOCUS_NONE
	result.theme_type_variation = variation
	return result


## A BBCode label in the theme's colours; `size` 0 keeps the theme's size.
static func rich(size: int = 0) -> RichTextLabel:
	var result: RichTextLabel = RichTextLabel.new()
	result.bbcode_enabled = true
	result.fit_content = true
	result.scroll_active = false
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size > 0:
		for key: String in ["normal_font_size", "bold_font_size", "italics_font_size"]:
			result.add_theme_font_size_override(key, size)
	return result


static func label(text: String, size: int = 0, colour: Color = Color(0, 0, 0, 0)) -> Label:
	var result: Label = Label.new()
	result.text = text
	if size > 0:
		result.add_theme_font_size_override("font_size", size)
	if colour.a > 0:
		result.add_theme_color_override("font_color", colour)
	return result


## A small coloured chip in BBCode ("Down", "Activating").
static func chip_bb(text: String, colour: Color) -> String:
	return "[bgcolor=#%s][color=#%s] %s [/color][/bgcolor]" % [colour.darkened(0.6).to_html(true), colour.to_html(false), text]
