class_name NetPanel
extends PanelContainer
## A match's online notices (brief 015; slimmed in brief 026b): notices
## (disconnected, rebuilt, refused) and the opponent's ask with Accept and
## Decline (undo, redo, override: ruling 7). Shown under the turn bar only
## while it has something to say. Who this screen is goes to the turn bar's
## badge and Save game / Leave to the game menu (the Hud). Reports presses
## as signals; never changes the state.

signal answered(accept: bool)
## Kept for older callers: the Hud's menu sends these now.
signal save_pressed
signal leave_pressed

## The Hud that shows the badge and the menu's Save game (set by main.gd).
var hud: Hud = null

var _notice: RichTextLabel
var _ask_box: HBoxContainer
var _ask_label: RichTextLabel


func _init() -> void:
	name = "NetPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_notice = BattleTheme.rich(15)
	_notice.custom_minimum_size = Vector2(440, 0)
	_notice.visible = false
	box.add_child(_notice)
	_ask_box = HBoxContainer.new()
	_ask_box.add_theme_constant_override("separation", 8)
	_ask_box.visible = false
	box.add_child(_ask_box)
	_ask_label = BattleTheme.rich(16)
	_ask_label.custom_minimum_size = Vector2(280, 0)
	_ask_box.add_child(_ask_label)
	var accept: Button = BattleTheme.button("Accept", "AcceptAskButton")
	accept.pressed.connect(func() -> void: _answer(true))
	_ask_box.add_child(accept)
	var decline: Button = BattleTheme.button("Decline", "DeclineAskButton")
	decline.pressed.connect(func() -> void: _answer(false))
	_ask_box.add_child(decline)
	visible = false


## Who this screen is (the turn bar's badge), and whether it may save.
func setup(status: String, can_save: bool) -> void:
	if hud != null:
		hud.set_badge(status)
		hud.set_can_save(can_save)


## A notice ("" hides it).
func show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = text != ""
	_fit()


## The opponent asks (undo, redo, an override).
func show_ask(text: String) -> void:
	_ask_label.text = "[b]%s[/b]" % text
	_ask_box.visible = true
	_fit()


func has_ask() -> bool:
	return _ask_box.visible


func _answer(accept: bool) -> void:
	_ask_box.visible = false
	_fit()
	answered.emit(accept)


func _fit() -> void:
	visible = _notice.visible or _ask_box.visible
	size = Vector2.ZERO
