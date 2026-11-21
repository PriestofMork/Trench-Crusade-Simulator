class_name EndScreen
extends Control
## The end of a match (brief 012; placeholder look, the designer will redo
## it): the winner or a draw, why, each player's VP, and buttons for a new
## game, quitting, and taking the last step back (a finished game accepts
## undo only). Shown over the table while the match is finished. Reports
## presses as signals; it never changes the state.

signal new_game_pressed
signal quit_pressed
signal undo_pressed

var _panel: PanelContainer
var _title: RichTextLabel
var _details: RichTextLabel


func _init() -> void:
	name = "EndScreen"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	_panel = PanelContainer.new()
	_panel.name = "EndPanel"
	_panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR))
	_panel.custom_minimum_size = Vector2(560, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	_title = UiStyle.rich(30)
	_title.name = "EndTitle"
	box.add_child(_title)
	_details = UiStyle.rich(18)
	_details.name = "EndDetails"
	box.add_child(_details)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var again: Button = UiStyle.button("New game", "NewGameButton")
	again.custom_minimum_size = Vector2(160, 42)
	again.pressed.connect(func() -> void: new_game_pressed.emit())
	row.add_child(again)
	var back: Button = UiStyle.button("Undo last step", "EndUndoButton")
	back.custom_minimum_size = Vector2(160, 42)
	back.pressed.connect(func() -> void: undo_pressed.emit())
	row.add_child(back)
	var quit: Button = UiStyle.button("Quit", "QuitButton")
	quit.custom_minimum_size = Vector2(160, 42)
	quit.pressed.connect(func() -> void: quit_pressed.emit())
	row.add_child(quit)


func _process(_delta: float) -> void:
	_panel.size.y = 0.0
	_panel.position = (size - _panel.size) / 2.0


func refresh(state: GameState) -> void:
	var m: MatchState = state.match_state
	visible = m != null and m.is_finished()
	if not visible:
		return
	if m.winner == MatchState.DRAW:
		_title.text = "[center][b]Draw[/b][/center]"
	else:
		_title.text = "[center][b]%s wins[/b][/center]" % UiStyle.player_bb(m.winner)
	var lines: PackedStringArray = PackedStringArray([m.end_reason, ""])
	for player: int in 2:
		var result: String = "draw"
		if m.winner != MatchState.DRAW:
			result = "win" if m.winner == player else "loss"
		lines.append("%s (%s): [b]%d VP[/b] — %s" % [UiStyle.player_bb(player), m.warbands[player].name, m.vp[player], result])
	var deeds: PackedStringArray = PackedStringArray()
	for deed: GloriousDeed in m.scenario.deeds():
		for player: int in 2:
			if m.deed_done(deed.id, player):
				deeds.append("%s (%s)" % [deed.label, UiStyle.player_name(player)])
	if not deeds.is_empty():
		lines.append("")
		lines.append("Glorious deeds: %s" % ", ".join(deeds))
	_details.text = "[center]%s[/center]" % "\n".join(lines)


func text() -> String:
	return "%s | %s" % [_title.get_parsed_text(), _details.get_parsed_text()]
