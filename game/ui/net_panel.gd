class_name NetPanel
extends PanelContainer
## A match's own small panel (brief 015): who this screen is online, notices
## (disconnected, rebuilt, refused), the opponent's ask with Accept and
## Decline (undo, redo, override: ruling 7), Save game (hot seat, or the host
## online: ruling 10) and Leave. Reports presses as signals; never changes the
## state.

signal answered(accept: bool)
signal save_pressed
signal leave_pressed

var _status: RichTextLabel
var _notice: RichTextLabel
var _ask_box: HBoxContainer
var _ask_label: RichTextLabel
var _save: Button


func _init() -> void:
	name = "NetPanel"
	add_theme_stylebox_override("panel", UiStyle.panel())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_status = UiStyle.rich(15)
	_status.custom_minimum_size = Vector2(320, 0)
	row.add_child(_status)
	_save = UiStyle.button("Save game", "SaveGameButton")
	_save.pressed.connect(func() -> void: save_pressed.emit())
	row.add_child(_save)
	var leave: Button = UiStyle.button("Leave", "LeaveButton")
	leave.tooltip_text = "Back to the start screen"
	leave.pressed.connect(func() -> void: leave_pressed.emit())
	row.add_child(leave)
	_notice = UiStyle.rich(15)
	_notice.custom_minimum_size = Vector2(520, 0)
	_notice.visible = false
	box.add_child(_notice)
	_ask_box = HBoxContainer.new()
	_ask_box.add_theme_constant_override("separation", 8)
	_ask_box.visible = false
	box.add_child(_ask_box)
	_ask_label = UiStyle.rich(16)
	_ask_label.custom_minimum_size = Vector2(340, 0)
	_ask_box.add_child(_ask_label)
	var accept: Button = UiStyle.button("Accept", "AcceptAskButton")
	accept.pressed.connect(func() -> void: _answer(true))
	_ask_box.add_child(accept)
	var decline: Button = UiStyle.button("Decline", "DeclineAskButton")
	decline.pressed.connect(func() -> void: _answer(false))
	_ask_box.add_child(decline)


## The line saying who this screen is, and whether it may save.
func setup(status: String, can_save: bool) -> void:
	_status.text = status
	_save.visible = can_save


## A notice under the status line ("" hides it).
func show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = text != ""


## The opponent asks (undo, redo, an override).
func show_ask(text: String) -> void:
	_ask_label.text = "[b]%s[/b]" % text
	_ask_box.visible = true


func has_ask() -> bool:
	return _ask_box.visible


func _answer(accept: bool) -> void:
	_ask_box.visible = false
	answered.emit(accept)
