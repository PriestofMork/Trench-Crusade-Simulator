class_name MatchHud
extends Control
## The match on screen (brief 012; laid out again in brief 026b): the
## right-hand scenario panel with the objectives and glorious deeds as
## folding sections (the turn and VP are in the Hud's turn bar); during deployment the models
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

## The panels, for BattleUi's layout: the right-hand scenario panel, the
## centre prompt (zone pick, morale), and the random scenario's panels.
var panel: PanelContainer
var prompt_panel: PanelContainer
var scenario_view: ScenarioPanel
var groups_view: GroupsPanel
## The turn bar's owner, for the score in text() (set by main.gd).
var hud: Hud = null
## The dice tray (kept for older callers; BattleUi places both).
var tray: Control = null

var _scroll: ScrollContainer
var _title: RichTextLabel
var _objectives: RichTextLabel
var _deeds: RichTextLabel
var _briefing: RichTextLabel
var _folds: Dictionary[String, Button] = {}
## Which sections are folded (remembered for the match).
var _folded: Dictionary[String, bool] = {"Briefing": true}
var _deploy_label: RichTextLabel
var _deploy_box: VBoxContainer
var _prompt_label: RichTextLabel
var _prompt_buttons: HBoxContainer
var _prompt_key: String = ""
var _deploy_key: String = ""
var _state: GameState = null
## Online (brief 015): the player this screen belongs to (-1: hot seat).
var local_player: int = -1:
	set(value):
		local_player = value
		if scenario_view != null:
			scenario_view.local_player = value
			groups_view.local_player = value
var _reserve_label: RichTextLabel
var _reserve_box: VBoxContainer
var _reserve_key: String = ""


func _init() -> void:
	name = "MatchHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	panel = PanelContainer.new()
	panel.name = "MatchPanel"
	panel.custom_minimum_size = Vector2(320, 0)
	add_child(panel)
	_scroll = ScrollContainer.new()
	_scroll.name = "MatchScroll"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)
	_scroll.add_child(box)
	_title = BattleTheme.rich(18)
	_title.name = "MatchTitle"
	box.add_child(_title)
	_deploy_label = BattleTheme.rich(15)
	_deploy_label.name = "DeployLabel"
	box.add_child(_deploy_label)
	_deploy_box = VBoxContainer.new()
	_deploy_box.name = "DeployList"
	_deploy_box.add_theme_constant_override("separation", 3)
	box.add_child(_deploy_box)
	_reserve_label = BattleTheme.rich(15)
	_reserve_label.name = "ReserveLabel"
	box.add_child(_reserve_label)
	_reserve_box = VBoxContainer.new()
	_reserve_box.name = "ReserveList"
	_reserve_box.add_theme_constant_override("separation", 3)
	box.add_child(_reserve_box)
	_briefing = _section(box, "Briefing")
	_objectives = _section(box, "Objectives")
	_objectives.name = "MatchObjectives"
	_deeds = _section(box, "Glorious deeds")
	_deeds.name = "MatchDeeds"

	scenario_view = ScenarioPanel.new()
	scenario_view.visible = false
	scenario_view.part_rolled.connect(func(part: String) -> void: part_rolled.emit(part))
	scenario_view.part_picked.connect(func(part: String, value: String) -> void: part_picked.emit(part, value))
	scenario_view.confirmed.connect(func(player: int) -> void: scenario_confirmed.emit(player))
	add_child(scenario_view)
	groups_view = GroupsPanel.new()
	groups_view.visible = false
	groups_view.groups_confirmed.connect(func(player: int, second: Array[int]) -> void: groups_confirmed.emit(player, second))
	add_child(groups_view)

	prompt_panel = PanelContainer.new()
	prompt_panel.name = "MatchPrompt"
	prompt_panel.theme_type_variation = "DecisionPanel"
	prompt_panel.custom_minimum_size = Vector2(560, 0)
	prompt_panel.visible = false
	add_child(prompt_panel)
	var prompt_box: VBoxContainer = VBoxContainer.new()
	prompt_box.add_theme_constant_override("separation", 10)
	prompt_panel.add_child(prompt_box)
	_prompt_label = BattleTheme.rich(18)
	prompt_box.add_child(_prompt_label)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_buttons.add_theme_constant_override("separation", 12)
	prompt_box.add_child(_prompt_buttons)


## A section that folds: a header button and its text under it.
func _section(box: VBoxContainer, heading: String) -> RichTextLabel:
	var fold: Button = BattleTheme.button("", "Fold_%s" % heading.replace(" ", ""), "RowButton")
	fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	fold.add_theme_color_override("font_color", UiStyle.GOLD_COLOUR)
	box.add_child(fold)
	var text: RichTextLabel = BattleTheme.rich(14)
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(text)
	_folds[heading] = fold
	fold.pressed.connect(func() -> void:
		_folded[heading] = not _folded.get(heading, false)
		_show_fold(heading, text)
	)
	_show_fold(heading, text)
	return text


func _show_fold(heading: String, text: RichTextLabel) -> void:
	var folded: bool = _folded.get(heading, false)
	_folds[heading].text = "%s %s" % ["▸" if folded else "▾", heading]
	text.visible = not folded and text.text != ""
	_folds[heading].visible = text.text != ""


## Limits the panel's height (it sits between the dice tray and the action bar).
func set_max_height(height: float) -> void:
	var content: float = (_scroll.get_child(0) as Control).get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = clampf(content, 0.0, maxf(height - 22.0, 60.0))
	panel.size = Vector2.ZERO


## Redraws everything from the state; `picked` is the entry the deploy mode
## would place.
func refresh(state: GameState, picked: int = -1) -> void:
	_state = state
	var m: MatchState = state.match_state
	visible = m != null
	if m == null:
		return
	_title.text = "[b]%s[/b]" % m.scenario.name
	var briefing: PackedStringArray = PackedStringArray()
	for line: String in m.scenario.briefing:
		briefing.append("[color=#%s]%s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), line.replace("[", "(").replace("]", ")")])
	_briefing.text = "\n".join(briefing)
	_objectives.text = _objectives_text(state)
	_deeds.text = _deeds_text(state)
	_show_fold("Briefing", _briefing)
	_show_fold("Objectives", _objectives)
	_show_fold("Glorious deeds", _deeds)
	_refresh_deployment(state, picked)
	_refresh_prompt(state)
	scenario_view.refresh(state)
	groups_view.refresh(state)
	_refresh_reserves(state)


## Each objective with who controls it (nothing written for nobody).
func _objectives_text(state: GameState) -> String:
	var m: MatchState = state.match_state
	var lines: PackedStringArray = PackedStringArray()
	for i: int in m.objective_pieces.size():
		var controller: int = Objectives.controller(state, m.objective_pieces[i]) if not m.is_deploying() else -1
		lines.append(_held(m.scenario.objectives[i].name, controller))
	# Brief 026: a random scenario's objective markers.
	var playing: bool = m.phase == MatchState.Phase.PLAY or m.phase == MatchState.Phase.END_OF_TURN or m.is_finished()
	for i: int in m.markers.size():
		lines.append(_held("Marker %d" % (i + 1), ObjectiveMarkers.controller(state, i) if playing else -1))
	return "\n".join(lines)


static func _held(what: String, controller: int) -> String:
	if controller < 0:
		return what
	return "%s  [color=#%s]%s[/color]" % [what, UiStyle.player_colour(controller).to_html(false), UiStyle.player_name(controller)]


## The deeds; a ✔ in a player's colour once that player has done it. The
## name's hover text is its rule.
func _deeds_text(state: GameState) -> String:
	var m: MatchState = state.match_state
	var deeds: Array[GloriousDeed] = m.scenario.deeds()
	if deeds.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray(["[color=#%s]%d VP each at the end[/color]" % [UiStyle.DIM_COLOUR.to_html(false), deeds[0].vp]])
	for deed: GloriousDeed in deeds:
		var ticks: PackedStringArray = PackedStringArray()
		for player: int in 2:
			if m.deed_done(deed.id, player):
				ticks.append("[color=#%s]✔ %s[/color]" % [UiStyle.player_colour(player).to_html(false), UiStyle.player_name(player).get_slice(" (", 0)])
		var meaning: String = deed.meaning.replace("\"", "″").replace("[", "(").replace("]", ")")
		lines.append("[hint=\"%s\"]%s[/hint]%s" % [meaning, deed.label, "  " + "  ".join(ticks) if not ticks.is_empty() else ""])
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
		var button: Button = BattleTheme.button(text, "Deploy_%d" % entry)
		button.toggle_mode = true
		button.set_pressed_no_signal(entry == picked)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = button.text
		button.custom_minimum_size.x = 280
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
			var button: Button = BattleTheme.button("Bring in: %s" % m.warbands[acting].entry_text(entry, state.rules.units, state.rules.items), "Reserve_%d" % entry)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.clip_text = true
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.tooltip_text = button.text
			button.custom_minimum_size.x = 280
			button.add_theme_color_override("font_color", UiStyle.player_colour(acting))
			button.disabled = not free
			button.pressed.connect(func() -> void: reserve_activated.emit(entry))
			_reserve_box.add_child(button)
	if Reserves.can_bring_in(state, acting):
		var end: Button = BattleTheme.button("End turn (keep the rest back)", "EndTurnReserves")
		end.disabled = end_error != ""
		end.tooltip_text = end_error
		end.pressed.connect(func() -> void: end_turn_pressed.emit())
		_reserve_box.add_child(end)
		if end_error != "" and free:
			var why: Label = BattleTheme.label(end_error, 13, UiStyle.DIM_COLOUR)
			why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			why.custom_minimum_size = Vector2(280, 0)
			_reserve_box.add_child(why)


## The random scenario's panel (for scripted checks).
func scenario_panel() -> ScenarioPanel:
	return scenario_view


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
	var skip: Button = BattleTheme.button("Skip (do not set it up)", "SkipDeployable")
	skip.pressed.connect(func() -> void: deployable_skipped.emit())
	_deploy_box.add_child(skip)


func _refresh_prompt(state: GameState) -> void:
	var pending: PendingDecision = state.pending
	var zone: bool = pending != null and pending.kind == PendingDecision.Kind.CHOOSE_ZONE
	var morale: bool = pending != null and pending.kind == PendingDecision.Kind.MORALE_CHOICE
	if pending != null and local_player >= 0 and not pending.is_for(local_player):
		zone = false
		morale = false
	prompt_panel.visible = zone or morale
	if not prompt_panel.visible:
		_prompt_key = ""
		return
	var key: String = "%s/%d" % [PendingDecision.Kind.keys()[pending.kind], pending.player]
	if key == _prompt_key:
		return
	_prompt_key = key
	prompt_panel.size = Vector2.ZERO
	for child: Node in _prompt_buttons.get_children():
		_prompt_buttons.remove_child(child)
		child.queue_free()
	var colour: Color = UiStyle.player_colour(pending.player)
	if zone:
		_prompt_label.text = "[center][b]Deployment zones[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		var zones: Array[DeploymentZone] = state.match_state.scenario.zones
		for i: int in zones.size():
			var button: Button = BattleTheme.button("Deploy %s" % zones[i].name, "Zone%d" % i)
			button.custom_minimum_size = Vector2(200, 38)
			button.add_theme_color_override("font_color", colour)
			var index: int = i
			button.pressed.connect(func() -> void: zone_chosen.emit(index))
			_prompt_buttons.add_child(button)
		return
	_prompt_label.text = "[center][b]Morale[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
	var shaken: Button = BattleTheme.button("Become Shaken", "MoraleShaken")
	shaken.custom_minimum_size = Vector2(200, 38)
	shaken.add_theme_color_override("font_color", colour)
	shaken.pressed.connect(func() -> void: morale_chosen.emit(false))
	_prompt_buttons.add_child(shaken)
	var flee: Button = BattleTheme.button("Flee (lose the game)", "MoraleFlee")
	flee.custom_minimum_size = Vector2(200, 38)
	flee.add_theme_color_override("font_color", UiStyle.BAD_COLOUR)
	flee.pressed.connect(func() -> void: morale_chosen.emit(true))
	_prompt_buttons.add_child(flee)


## The panel's text (for scripted checks).
func text() -> String:
	var score: String = hud.score_text(_state) if hud != null and _state != null else ""
	return "%s | %s | %s | %s" % [_title.get_parsed_text(), score, _objectives.get_parsed_text() + "\n" + _deeds.get_parsed_text(), _deploy_label.get_parsed_text()]


## The prompt's text, or "" when it is closed (for scripted checks).
func prompt_text() -> String:
	return _prompt_label.get_parsed_text() if prompt_panel.visible else ""
