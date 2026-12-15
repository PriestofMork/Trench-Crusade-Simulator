class_name RosterPanel
extends PanelContainer
## The roster down the left edge (brief 026b, ruling 5): a slim list of one
## warband's models, each with its state (ready, activating, activated,
## Down, Out of Action, in reserve), dimmed when done. A click selects the
## model, a double click selects it and zooms in. The header switch shows the
## other warband instead (read only: for checking their stats). Reads state;
## reports picks as a signal.

## A model's row was clicked (`zoom`: double click).
signal model_picked(id: int, zoom: bool)

var _header: RichTextLabel
var _switch: Button
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _key: String = ""
## Showing the other warband than the one to act.
var _other: bool = false
## The warband shown last.
var shown_player: int = 0


func _init() -> void:
	name = "Roster"
	custom_minimum_size = Vector2(270, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	_header = BattleTheme.rich(15)
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(_header)
	_switch = BattleTheme.button("Enemy", "RosterSwitch", "SmallButton")
	_switch.toggle_mode = true
	_switch.tooltip_text = "Show the other warband (read only)"
	_switch.toggled.connect(func(on: bool) -> void:
		_other = on
		_key = ""
	)
	head.add_child(_switch)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.name = "RosterRows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 1)
	_scroll.add_child(_rows)


## Limits the list's height (the panel sits between the top bar and the unit card).
func set_max_height(height: float) -> void:
	var rows_height: float = _rows.get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = clampf(rows_height, 0.0, maxf(height - 50.0, 40.0))


## Redraws the rows for `player`'s warband (or the other one, when switched).
func refresh(state: GameState, player: int, selected_id: int) -> void:
	visible = player >= 0 and state.turn.turn > 0
	if not visible:
		return
	shown_player = 1 - player if _other else player
	var t: TurnState = state.turn
	var rows: Array = []
	for model: ModelState in state.models:
		if model.player == shown_player and not model.is_deployable():
			rows.append([model.id, ModelNames.name_of(state, model), state_text(state, model), _done(state, model)])
	var m: MatchState = state.match_state
	if m != null:
		for entry: Variant in m.reserves[shown_player]:
			rows.append([-1, m.warbands[shown_player].entry_text(int(entry), state.rules.units, state.rules.items).get_slice(" (", 0), "in reserve", true])
	var key: String = "%d/%s/%d/%d" % [shown_player, str(rows), selected_id, t.player_to_act]
	if key == _key:
		return
	_key = key
	_header.text = "[b][color=#%s]%s[/color][/b]" % [UiStyle.player_colour(shown_player).to_html(false), UiStyle.player_name(shown_player)]
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for row: Array in rows:
		var id: int = row[0]
		var button: Button = BattleTheme.button("", "RosterModel%d" % id if id >= 0 else "RosterReserve", "RowButton")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.clip_text = true
		button.text = "%s  ·  %s" % [row[1], row[2]]
		button.tooltip_text = "%s: %s" % [row[1], row[2]]
		var colour: Color = UiStyle.player_colour(shown_player)
		if bool(row[3]):
			colour = colour.darkened(0.55)
		button.add_theme_color_override("font_color", colour)
		button.add_theme_font_size_override("font_size", 15)
		button.toggle_mode = true
		button.set_pressed_no_signal(id == selected_id and id >= 0)
		if id < 0:
			button.disabled = true
		else:
			button.pressed.connect(func() -> void: model_picked.emit(id, false))
			button.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and (event as InputEventMouseButton).double_click:
					model_picked.emit(id, true)
			)
		_rows.add_child(button)


## A model's state in the roster: ready, activating, activated, Down, Out of Action.
static func state_text(state: GameState, model: ModelState) -> String:
	if model.removed:
		return "removed"
	if not model.on_table():
		return "Out of Action"
	var t: TurnState = state.turn
	var text: String = "ready"
	if t.in_activation(model.id):
		text = "activating"
	elif t.has_activated(model.id):
		text = "activated"
	return text + (", Down" if model.down else "")


static func _done(state: GameState, model: ModelState) -> bool:
	return not model.on_table() or (state.turn.has_activated(model.id) and not state.turn.in_activation(model.id))


## The next model of `player` that may activate now after `current` (Tab;
## `step` -1: the one before, Shift+Tab), in id order, wrapping round; -1 if
## none. A model in the middle of its activation counts as ready.
static func next_ready(state: GameState, player: int, current: int, step: int = 1) -> int:
	var ready: Array[int] = []
	for model: ModelState in state.models:
		if model.player == player and TurnFlow.activation_error(state, player, model) == "":
			ready.append(model.id)
	if ready.is_empty():
		return -1
	ready.sort()
	if step < 0:
		ready.reverse()
	for id: int in ready:
		if (step > 0 and id > current) or (step < 0 and id < current):
			return id
	return ready[0]
