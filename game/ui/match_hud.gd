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
## Brief 026, random scenarios: a part rolled or picked, a player's confirmation.
signal part_rolled(part: String)
signal part_picked(part: String, value: String)
signal scenario_confirmed(player: int)
## SPLIT_WARBAND: `player`'s second group.
signal groups_confirmed(player: int, second: Array[int])
## The player to act brings reinforcement `entry` in, or ends their turn keeping them back.
signal reserve_activated(entry: int)
signal end_turn_pressed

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
var local_player: int = -1:
	set(value):
		local_player = value
		if _scenario_panel != null:
			_scenario_panel.local_player = value
			_groups_panel.local_player = value
## Brief 026: the random scenario's panels, and the reinforcements.
var _scenario_panel: ScenarioPanel
var _groups_panel: GroupsPanel
var _reserve_label: RichTextLabel
var _reserve_box: VBoxContainer
var _reserve_key: String = ""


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
	_reserve_label = UiStyle.rich(15)
	_reserve_label.name = "ReserveLabel"
	box.add_child(_reserve_label)
	_reserve_box = VBoxContainer.new()
	_reserve_box.name = "ReserveList"
	_reserve_box.add_theme_constant_override("separation", 4)
	box.add_child(_reserve_box)

	_scenario_panel = ScenarioPanel.new()
	_scenario_panel.visible = false
	_scenario_panel.part_rolled.connect(func(part: String) -> void: part_rolled.emit(part))
	_scenario_panel.part_picked.connect(func(part: String, value: String) -> void: part_picked.emit(part, value))
	_scenario_panel.confirmed.connect(func(player: int) -> void: scenario_confirmed.emit(player))
	add_child(_scenario_panel)
	_groups_panel = GroupsPanel.new()
	_groups_panel.visible = false
	_groups_panel.groups_confirmed.connect(func(player: int, second: Array[int]) -> void: groups_confirmed.emit(player, second))
	add_child(_groups_panel)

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
	for centred: PanelContainer in [_scenario_panel, _groups_panel] as Array[PanelContainer]:
		centred.size.y = 0.0
		centred.position = Vector2((view.x - centred.size.x) / 2.0, 70.0)


## Redraws everything from the state; `picked` is the entry the deploy mode
## would place.
func refresh(state: GameState, picked: int = -1) -> void:
	var m: MatchState = state.match_state
	visible = m != null
	if m == null:
		return
	var t: TurnState = state.turn
	var when: String = "Deployment"
	if m.phase == MatchState.Phase.SCENARIO:
		when = "rolling the scenario"
	elif m.is_finished():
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
	_scenario_panel.refresh(state)
	_groups_panel.refresh(state)
	_refresh_reserves(state)


func _objectives_text(state: GameState) -> String:
	var m: MatchState = state.match_state
	var lines: PackedStringArray = PackedStringArray()
	if not m.objective_pieces.is_empty():
		lines.append("[b]Objectives[/b]")
		for i: int in m.objective_pieces.size():
			var controller: int = Objectives.controller(state, m.objective_pieces[i]) if not m.is_deploying() else -1
			lines.append("  %s: %s" % [m.scenario.objectives[i].name, UiStyle.player_bb(controller) if controller >= 0 else "nobody"])
	# Brief 026: a random scenario's briefing and its objective markers.
	for line: String in m.scenario.briefing:
		lines.append("[color=#%s]%s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), line.replace("[", "(").replace("]", ")")])
	if not m.markers.is_empty():
		lines.append("[b]Objective markers[/b]")
		var playing: bool = m.phase == MatchState.Phase.PLAY or m.phase == MatchState.Phase.END_OF_TURN or m.is_finished()
		for i: int in m.markers.size():
			var holder: int = ObjectiveMarkers.controller(state, i) if playing else -1
			lines.append("  Marker %d: %s" % [i + 1, UiStyle.player_bb(holder) if holder >= 0 else "nobody"])
	var deeds: Array[GloriousDeed] = m.scenario.deeds()
	if not deeds.is_empty():
		lines.append("[b]Glorious deeds[/b] (%d VP each at the end)" % deeds[0].vp)
		for deed: GloriousDeed in deeds:
			var ticks: PackedStringArray = PackedStringArray()
			for player: int in 2:
				var mark: String = "✔" if m.deed_done(deed.id, player) else "·"
				ticks.append("[color=#%s]%s P%d[/color]" % [UiStyle.player_colour(player).to_html(false), mark, player + 1])
			var meaning: String = deed.meaning.replace("\"", "″").replace("[", "(").replace("]", ")")
			lines.append("  [hint=\"%s\"]%s[/hint]: %s" % [meaning, deed.label, "  ".join(ticks)])
	return "\n".join(lines)


func _refresh_deployment(state: GameState, picked: int) -> void:
	var m: MatchState = state.match_state
	var pending: PendingDecision = state.pending
	if pending != null and pending.kind == PendingDecision.Kind.PLACE_DEPLOYABLE:
		_refresh_deployable(state)
		return
	# Brief 026: a marker or a reinforcement to place (MarkerMode, ReserveMode).
	if pending != null and (pending.kind == PendingDecision.Kind.PLACE_MARKER or pending.kind == PendingDecision.Kind.PLACE_RESERVE):
		_deploy_label.visible = true
		_deploy_box.visible = false
		_deploy_key = ""
		var mine: bool = local_player < 0 or pending.is_for(local_player)
		_deploy_label.text = "%s: %s%s" % [UiStyle.player_bb(pending.player), pending.prompt, " Click the table." if mine else ""]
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


## Brief 026: the reinforcements off the table; for the player to act, a
## button per one that may come in now, and End turn (disabled with the
## reason when it is not allowed).
func _refresh_reserves(state: GameState) -> void:
	var m: MatchState = state.match_state
	var split: ReserveRule = Reserves.of(state)
	var show: bool = split != null and (m.phase == MatchState.Phase.PLAY or m.phase == MatchState.Phase.END_OF_TURN)
	_reserve_label.visible = show
	_reserve_box.visible = show
	if not show:
		_reserve_key = ""
		return
	var lines: PackedStringArray = PackedStringArray(["[b]Reserves[/b] (%s)" % split.label])
	for player: int in 2:
		var off: int = m.reserves[player].size()
		var text: String = "  %s: %d off the table" % [UiStyle.player_bb(player), off]
		if not m.collapsed[player].is_empty():
			text += ", %d lost in the tunnel" % m.collapsed[player].size()
		lines.append(text)
	var t: TurnState = state.turn
	var acting: int = t.player_to_act
	var mine: bool = acting >= 0 and (local_player < 0 or local_player == acting)
	var available: Array[int] = Reserves.available(state, acting) if mine else ([] as Array[int])
	var end_error: String = Reserves.end_turn_error(state, acting) if mine else "Not your turn."
	if mine and Reserves.compulsory(state, acting):
		lines.append("[color=#%s]Every reinforcement must come in this turn.[/color]" % UiStyle.GOLD_COLOUR.to_html(false))
	_reserve_label.text = "\n".join(lines)
	var free: bool = state.pending == null and state.active_roll == null and t.active_model_id == -1
	var key: String = "%d/%s/%s/%s/%s" % [acting, str(available), end_error, free, Reserves.can_bring_in(state, acting) if acting >= 0 else false]
	if key == _reserve_key:
		return
	_reserve_key = key
	for child: Node in _reserve_box.get_children():
		_reserve_box.remove_child(child)
		child.queue_free()
	if not mine:
		return
	if Reserves.can_bring_in(state, acting):
		for entry: int in available:
			var button: Button = UiStyle.button("Bring in: %s" % m.warbands[acting].entry_text(entry, state.rules.units, state.rules.items), "Reserve_%d" % entry)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.add_theme_color_override("font_color", UiStyle.player_colour(acting))
			button.disabled = not free
			button.pressed.connect(func() -> void: reserve_activated.emit(entry))
			_reserve_box.add_child(button)
	if Reserves.can_bring_in(state, acting):
		var end: Button = UiStyle.button("End turn (keep the rest back)", "EndTurnReserves")
		end.disabled = end_error != ""
		end.tooltip_text = end_error
		end.pressed.connect(func() -> void: end_turn_pressed.emit())
		_reserve_box.add_child(end)
		if end_error != "" and free:
			var why: Label = UiStyle.label(end_error, 13, UiStyle.DIM_COLOUR)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			why.custom_minimum_size = Vector2(380, 0)
			_reserve_box.add_child(why)


## The random scenario's panel (for scripted checks).
func scenario_panel() -> ScenarioPanel:
	return _scenario_panel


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
