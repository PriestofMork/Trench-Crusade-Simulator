class_name MatchHud
extends Control
## The match on screen (brief 012; placeholder look, the designer will redo
## it): the scenario and turn of the total, each player's VP and whether
## their warband is Shaken, the objectives with who controls each, the
## glorious deeds with who completed them; during deployment the models
## still to place (a click picks one); and the prompts of the match's own
## decisions: the zone pick and the Shaken-or-flee choice. Reads core state
## and reports presses as signals; it never changes the state.

## Deployment: the placing player picked warband entry `entry`.
signal entry_picked(entry: int)
## CHOOSE_ZONE: the winner picked `zone`.
signal zone_chosen(zone: int)
## MORALE_CHOICE: Shaken (false) or flee (true).
signal morale_chosen(flee: bool)
## PLACE_DEPLOYABLE (brief 023): the player skips setting the piece up.
signal deployable_skipped

var _panel: PanelContainer
var _title: RichTextLabel
var _score: RichTextLabel
var _objectives: RichTextLabel
var _deploy_label: RichTextLabel
var _deploy_box: VBoxContainer
var _prompt_panel: PanelContainer
var _prompt_label: RichTextLabel
var _prompt_buttons: HBoxContainer
var _prompt_key: String = ""
## The dice tray: the panel sits under it, in the right-hand column (set by main.gd).
var tray: Control = null
var _deploy_key: String = ""
## Online (brief 015): the player this screen belongs to (-1: hot seat).
var local_player: int = -1


func _init() -> void:
	name = "MatchHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_panel = PanelContainer.new()
	_panel.name = "MatchPanel"
	_panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.5)))
	_panel.custom_minimum_size = Vector2(420, 0)
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_title = UiStyle.rich(18)
	_title.name = "MatchTitle"
	box.add_child(_title)
	_score = UiStyle.rich(16)
	_score.name = "MatchScore"
	box.add_child(_score)
	_objectives = UiStyle.rich(14)
	_objectives.name = "MatchObjectives"
	_objectives.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_objectives)
	_deploy_label = UiStyle.rich(15)
	_deploy_label.name = "DeployLabel"
	box.add_child(_deploy_label)
	_deploy_box = VBoxContainer.new()
	_deploy_box.name = "DeployList"
	_deploy_box.add_theme_constant_override("separation", 4)
	box.add_child(_deploy_box)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "MatchPrompt"
	_prompt_panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.3)))
	_prompt_panel.custom_minimum_size = Vector2(560, 0)
	_prompt_panel.visible = false
	add_child(_prompt_panel)
	var prompt_box: VBoxContainer = VBoxContainer.new()
	prompt_box.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(prompt_box)
	_prompt_label = UiStyle.rich(18)
	prompt_box.add_child(_prompt_label)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_buttons.add_theme_constant_override("separation", 12)
	prompt_box.add_child(_prompt_buttons)


func _process(_delta: float) -> void:
	var view: Vector2 = size
	_panel.size.y = 0.0
	# The right-hand column, under the dice tray (the left one holds the turn
	# status and the selected model's panel).
	var top: float = 16.0
	if tray != null and tray.visible:
		top = tray.position.y + tray.size.y + 10.0
	_panel.position = Vector2(view.x - _panel.size.x - 16.0, top)
	_prompt_panel.size.y = 0.0
	_prompt_panel.position = Vector2((view.x - _prompt_panel.size.x) / 2.0, view.y * 0.38)


## Redraws everything from the state; `picked` is the entry the deploy mode
## would place.
func refresh(state: GameState, picked: int = -1) -> void:
	var m: MatchState = state.match_state
	visible = m != null
	if m == null:
		return
	var t: TurnState = state.turn
	var when: String = "Deployment"
	if m.is_finished():
		when = "Game over"
	elif t.turn > 0:
		when = "Turn %d of %d" % [t.turn, m.scenario.turns]
	_title.text = "[b]%s[/b] — %s" % [m.scenario.name, when]
	var lines: PackedStringArray = PackedStringArray()
	for player: int in 2:
		var line: String = "%s: [b]%d VP[/b]  (%s)" % [UiStyle.player_bb(player), m.vp[player], m.warbands[player].name]
		if Morale.is_shaken(state, player):
			line += "  [color=#%s]Shaken[/color]" % UiStyle.BAD_COLOUR.to_html(false)
		lines.append(line)
	_score.text = "\n".join(lines)
	_objectives.text = _objectives_text(state)
	_refresh_deployment(state, picked)
	_refresh_prompt(state)


func _objectives_text(state: GameState) -> String:
	var m: MatchState = state.match_state
	var lines: PackedStringArray = PackedStringArray()
	if not m.objective_pieces.is_empty():
		lines.append("[b]Objectives[/b]")
		for i: int in m.objective_pieces.size():
			var controller: int = Objectives.controller(state, m.objective_pieces[i]) if not m.is_deploying() else -1
			lines.append("  %s: %s" % [m.scenario.objectives[i].name, UiStyle.player_bb(controller) if controller >= 0 else "nobody"])
	var deeds: Array[GloriousDeed] = m.scenario.deeds()
	if not deeds.is_empty():
		lines.append("[b]Glorious deeds[/b] (%d VP each at the end)" % deeds[0].vp)
		for deed: GloriousDeed in deeds:
			var who: PackedStringArray = PackedStringArray()
			for player: int in 2:
				if m.deed_done(deed.id, player):
					who.append(UiStyle.player_bb(player))
			var meaning: String = deed.meaning.replace("\"", "″").replace("[", "(").replace("]", ")")
			lines.append("  [hint=\"%s\"]%s[/hint]: %s" % [meaning, deed.label, ", ".join(who) if not who.is_empty() else "—"])
	return "\n".join(lines)


func _refresh_deployment(state: GameState, picked: int) -> void:
	var m: MatchState = state.match_state
	var pending: PendingDecision = state.pending
	if pending != null and pending.kind == PendingDecision.Kind.PLACE_DEPLOYABLE:
		_refresh_deployable(state)
		return
	var placing: bool = DeployMode.is_pending(state) and (local_player < 0 or pending.is_for(local_player))
	if DeployMode.is_pending(state) and not placing:
		_deploy_label.visible = true
		_deploy_box.visible = false
		_deploy_key = ""
		_deploy_label.text = "[b]Deployment[/b]: waiting for %s to place a model." % UiStyle.player_bb(pending.player)
		return
	_deploy_label.visible = placing
	_deploy_box.visible = placing
	if not placing:
		_deploy_key = ""
		_deploy_label.text = ""
		return
	var player: int = pending.player
	var where: String = "anywhere out of every enemy's sight and 8\" from them" if m.late_stage else "in the %s zone" % m.scenario.zones[m.zones[player]].name
	_deploy_label.text = "[b]Deployment[/b]: %s places a model %s. Pick one, then click the table:" % [UiStyle.player_bb(player), where]
	var left: Array = m.stage_entries(player)
	var key: String = "%d/%s/%d" % [player, str(left), picked]
	if key == _deploy_key:
		return
	_deploy_key = key
	for child: Node in _deploy_box.get_children():
		_deploy_box.remove_child(child)
		child.queue_free()
	for index: Variant in left:
		var entry: int = int(index)
		var text: String = m.warbands[player].entry_text(entry, state.rules.units, state.rules.items)
		var button: Button = UiStyle.button(text, "Deploy_%d" % entry)
		button.toggle_mode = true
		button.set_pressed_no_signal(entry == picked)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color", UiStyle.player_colour(player))
		button.pressed.connect(func() -> void: entry_picked.emit(entry))
		_deploy_box.add_child(button)


## Brief 023: a deployable piece (the Field Shrine) waits to be set up.
func _refresh_deployable(state: GameState) -> void:
	var pending: PendingDecision = state.pending
	var mine: bool = local_player < 0 or pending.is_for(local_player)
	_deploy_label.visible = true
	_deploy_box.visible = mine
	if not mine:
		_deploy_key = ""
		_deploy_label.text = "[b]Deployment[/b]: waiting for %s to set up a piece." % UiStyle.player_bb(pending.player)
		return
	_deploy_label.text = "[b]Deployment[/b]: %s: %s Click the table:" % [UiStyle.player_bb(pending.player), pending.prompt]
	var key: String = "deployable/%d/%d" % [pending.player, pending.model_id]
	if key == _deploy_key:
		return
	_deploy_key = key
	for child: Node in _deploy_box.get_children():
		_deploy_box.remove_child(child)
		child.queue_free()
	var skip: Button = UiStyle.button("Skip (do not set it up)", "SkipDeployable")
	skip.pressed.connect(func() -> void: deployable_skipped.emit())
	_deploy_box.add_child(skip)


func _refresh_prompt(state: GameState) -> void:
	var pending: PendingDecision = state.pending
	var zone: bool = pending != null and pending.kind == PendingDecision.Kind.CHOOSE_ZONE
	var morale: bool = pending != null and pending.kind == PendingDecision.Kind.MORALE_CHOICE
	if pending != null and local_player >= 0 and not pending.is_for(local_player):
		zone = false
		morale = false
	_prompt_panel.visible = zone or morale
	if not _prompt_panel.visible:
		_prompt_key = ""
		return
	var key: String = "%s/%d" % [PendingDecision.Kind.keys()[pending.kind], pending.player]
	if key == _prompt_key:
		return
	_prompt_key = key
	for child: Node in _prompt_buttons.get_children():
		_prompt_buttons.remove_child(child)
		child.queue_free()
	var colour: Color = UiStyle.player_colour(pending.player)
	if zone:
		_prompt_label.text = "[center][b]Deployment zones[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		var zones: Array[DeploymentZone] = state.match_state.scenario.zones
		for i: int in zones.size():
			var button: Button = UiStyle.button("Deploy %s" % zones[i].name, "Zone%d" % i)
			button.custom_minimum_size = Vector2(200, 38)
			button.add_theme_color_override("font_color", colour)
			var index: int = i
			button.pressed.connect(func() -> void: zone_chosen.emit(index))
			_prompt_buttons.add_child(button)
		return
	_prompt_label.text = "[center][b]Morale[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
	var shaken: Button = UiStyle.button("Become Shaken", "MoraleShaken")
	shaken.custom_minimum_size = Vector2(200, 38)
	shaken.add_theme_color_override("font_color", colour)
	shaken.pressed.connect(func() -> void: morale_chosen.emit(false))
	_prompt_buttons.add_child(shaken)
	var flee: Button = UiStyle.button("Flee (lose the game)", "MoraleFlee")
	flee.custom_minimum_size = Vector2(200, 38)
	flee.add_theme_color_override("font_color", UiStyle.BAD_COLOUR)
	flee.pressed.connect(func() -> void: morale_chosen.emit(true))
	_prompt_buttons.add_child(flee)


## The panel's text (for scripted checks).
func text() -> String:
	return "%s | %s | %s | %s" % [_title.get_parsed_text(), _score.get_parsed_text(), _objectives.get_parsed_text(), _deploy_label.get_parsed_text()]


## The prompt's text, or "" when it is closed (for scripted checks).
func prompt_text() -> String:
	return _prompt_label.get_parsed_text() if _prompt_panel.visible else ""
