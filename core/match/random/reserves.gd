class_name Reserves
extends RefCounted
## Splitting the warband and reinforcements (brief 026, ruling 4;
## docs/rules/random-scenarios.md), for the deployments that name a reserve
## rule (ReserveRule):
## - set-up: each player names their second group (SetGroupsCommand),
##   checked by the rule; the first group deploys normally (with Chance
##   Encounter neither does);
## - play: the reinforcements sit off the table. On their go a player may
##   activate one (ActivateReserveCommand) instead of a model on the table;
##   Fog of War rolls its zone first. They place it (PlaceReserveCommand)
##   where the rule allows, and its activation goes on as normal (Tunnels: no
##   Dash). A player with only reinforcements left may end their turn
##   (EndTurnCommand), unless the rule makes them compulsory this turn;
## - reinforcements count for morale from the start (ruling); Tunnels'
##   reinforcements not placed by the end of turn 3 are Out of Action.

const NO_DASH: StringName = &"no_dash"
const DASH: StringName = &"dash"
## Context id on the Fog of War zone roll: the entry coming in.
const ENTRY: StringName = &"reserve_entry"

static var _rules: Dictionary[StringName, ReserveRule] = {}


## The rule registered as `id`, or null.
static func rule(id: StringName) -> ReserveRule:
	if _rules.is_empty():
		for each: ReserveRule in [TunnelsRule.new(), FogOfWarRule.new(), ChanceEncounterRule.new()] as Array[ReserveRule]:
			_rules[each.id] = each
	return _rules.get(id, null)


## The rule of the match in `state`, or null.
static func of(state: GameState) -> ReserveRule:
	var m: MatchState = state.match_state
	if m == null or m.scenario == null or m.scenario.reserve_rule == &"":
		return null
	return rule(m.scenario.reserve_rule)


# --- Groups ---------------------------------------------------------------------


## Asks for the groups of the players who have not set them. Returns whether it asked.
static func ask_groups(state: GameState, events: Array[GameEvent]) -> bool:
	var m: MatchState = state.match_state
	var split: ReserveRule = of(state)
	if split == null or (m.groups_set[0] and m.groups_set[1]):
		return false
	var player: int = PendingDecision.EITHER_PLAYER
	if m.groups_set[0] != m.groups_set[1]:
		player = 0 if not m.groups_set[0] else 1
	TurnFlow.ask(state, PendingDecision.new(
		PendingDecision.Kind.SPLIT_WARBAND, player, "Split your warband into two groups. %s" % split.group_hint()
	), events)
	return true


## Why `player` may not set `second` as their second group now, or "".
static func groups_error(state: GameState, player: int, second: Array[int]) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.SPLIT_WARBAND, player)
	if error != "":
		return error
	var m: MatchState = state.match_state
	if m.groups_set[player]:
		return "Your groups are already set."
	var seen: Dictionary[int, bool] = {}
	for entry: int in second:
		if entry < 0 or entry >= m.warbands[player].size():
			return "There is no model %d in your warband." % entry
		if seen.has(entry):
			return "Model %d is listed twice." % entry
		seen[entry] = true
	return of(state).group_error(state, player, second)


## Sets `player`'s groups (already checked); once both are set, deployment goes on.
static func set_groups(state: GameState, player: int, second: Array[int], events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var split: ReserveRule = of(state)
	state.pending = null
	m.groups_set[player] = true
	var off: Array = []
	if split.all_reserves():
		for entry: int in m.warbands[player].size():
			off.append(entry)
		m.wave_two[player] = second.duplicate()
	else:
		off = second.duplicate()
	off.sort()
	m.reserves[player] = off
	for entry: Variant in off:
		m.to_place[player].erase(entry)
		m.late[player].erase(entry)
	events.append(GameEvent.new(GameEvent.Kind.GROUPS_SET, player, -1, {"second": second.duplicate()}))
	if not ask_groups(state, events):
		Deployment.continue_setup(state, events)


# --- In play -----------------------------------------------------------------------


## The reinforcements `player` may activate now (whether or not it is their go).
static func available(state: GameState, player: int) -> Array[int]:
	var split: ReserveRule = of(state)
	if split == null or state.match_state.phase != MatchState.Phase.PLAY:
		return [] as Array[int]
	return split.available(state, player)


## Whether `player` still has an activation to take this turn from their
## reinforcements (they have not ended their turn without them).
static func can_bring_in(state: GameState, player: int) -> bool:
	var m: MatchState = state.match_state
	if m == null or m.held_turn[player] == state.turn.turn:
		return false
	return not available(state, player).is_empty()


## Whether `player`'s reinforcements available now must come in this turn.
static func compulsory(state: GameState, player: int) -> bool:
	var split: ReserveRule = of(state)
	return split != null and not available(state, player).is_empty() and split.compulsory(state, player)


## Why `player` may not activate reinforcement `entry` now, or "".
static func activate_error(state: GameState, player: int, entry: int) -> String:
	var m: MatchState = state.match_state
	if m == null or m.phase != MatchState.Phase.PLAY:
		return "Reinforcements come in during the game."
	var t: TurnState = state.turn
	if state.pending != null:
		return "Waiting for a decision first."
	if state.active_roll != null or not state.interrupts.is_empty():
		return "A roll is under way."
	if state.resolution != null:
		return "A move is under way."
	if player != t.player_to_act:
		return "It is player %d's turn to act, not player %d's." % [t.player_to_act + 1, player + 1]
	if t.active_model_id != -1:
		return "Model %d is activating; end its activation first." % t.active_model_id
	if not available(state, player).has(entry):
		return "That model cannot come in now."
	if t.forced_model_id != -1:
		var forced: ModelState = state.get_model(t.forced_model_id)
		if forced != null and forced.player == player and forced.is_fighter() and not t.has_activated(forced.id):
			return "Hold Your Fire!: the next activation must be model %d." % forced.id
	return ""


## Activates reinforcement `entry` (already checked): Fog of War rolls its
## zone first; then its player places it.
static func activate(state: GameState, player: int, entry: int, events: Array[GameEvent]) -> void:
	var split: ReserveRule = of(state)
	var name: String = state.match_state.warbands[player].entries[entry].name
	events.append(GameEvent.new(GameEvent.Kind.RESERVE_ACTIVATED, player, -1, {"entry": entry, "text": "%s activates a reinforcement: %s." % ["Player %d" % (player + 1), name]}))
	if not split.rolls_zone():
		_ask_place(state, player, entry, -1, events)
		return
	var request: RollRequest = RollRequest.d6(player, -1, -1, &"", "Fog of War: where %s comes in" % name)
	request.context = {ENTRY: entry}
	request.on_resolved = _on_zone_roll
	RollPipeline.start(state, request, events)


static func _on_zone_roll(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var player: int = result.request.roller
	var entry: int = int(result.request.context[ENTRY])
	var zone: int = FogOfWarRule.ZONE_FOR_ROLL[clampi(result.total, 1, 6)]
	if zone >= 0:
		_ask_place(state, player, entry, zone, events)
		return
	var chooser: int = 1 - player if result.total <= 1 else player
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.OPTION_CHOICE, chooser,
		"Fog of War rolled %d: %s picks the zone where player %d's reinforcement comes in." % [result.total, "you (the opponent)" if chooser != player else "you", player + 1]
	)
	var zones: Array[DeploymentZone] = state.match_state.scenario.zones
	for i: int in zones.size():
		decision.options.append(Vector2i(entry, i))
		decision.option_labels.append(zones[i].name)
	decision.on_choice = _on_zone_chosen
	TurnFlow.ask(state, decision, events)


static func _on_zone_chosen(state: GameState, option: Vector2i, events: Array[GameEvent]) -> void:
	_ask_place(state, state.turn.player_to_act, option.x, option.y, events)


static func _ask_place(state: GameState, player: int, entry: int, zone: int, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var where: String = "where its rule allows"
	match m.scenario.reserve_rule:
		&"tunnels":
			where = "within 6\" of your tunnel marker, more than 1\" from enemies"
		&"fog_of_war":
			where = "wholly in the %s zone, touching the table edge, more than 1\" from enemies" % m.scenario.zones[zone].name
		&"chance_encounter":
			where = "wholly in your zone, touching the table edge, more than 1\" from enemies"
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.PLACE_RESERVE, player, "Place %s %s." % [m.warbands[player].entries[entry].name, where]
	)
	decision.entry = entry
	decision.zone = zone
	TurnFlow.ask(state, decision, events)


## Why `player` may not place the pending reinforcement at `position`, or "".
static func place_error(state: GameState, player: int, position: Vector3) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.PLACE_RESERVE, player)
	if error != "":
		return error
	var decision: PendingDecision = state.pending
	var base: int = ReserveRule.base_of(state, player, decision.entry)
	var radius: float = BaseSizes.radius_inches(base)
	error = of(state).place_error(state, player, decision.entry, decision.zone, position, radius)
	if error != "":
		return error
	error = ReserveRule.enemy_gap_error(state, player, position, radius, BaseSizes.height_inches(base))
	if error != "":
		return error
	return Deployment.place_command(state, player, decision.entry, position).validate(state)


## Places the pending reinforcement (already checked) and starts its activation.
static func place(state: GameState, player: int, position: Vector3, events: Array[GameEvent]) -> int:
	var m: MatchState = state.match_state
	var entry: int = state.pending.entry
	state.pending = null
	var command: PlaceModelCommand = Deployment.place_command(state, player, entry, position)
	command.validate(state)
	command.apply(state)
	var model: ModelState = state.get_model(command.placed_model_id)
	m.reserves[player].erase(entry)
	m.wave_two[player].erase(entry)
	m.placed[model.id] = [player, entry]
	events.append(GameEvent.new(GameEvent.Kind.MODEL_DEPLOYED, player, model.id, {"entry": entry, "at": position, "late": false, "reserve": true}))
	Fireteams.on_deployed(state, player, entry, model.id)
	TurnFlow.begin_activation(state, model, events)
	if of(state).no_dash():
		state.turn.effects.append(NO_DASH)
	return model.id


## Why `player` may not end their turn now (keeping their reinforcements back), or "".
static func end_turn_error(state: GameState, player: int) -> String:
	var m: MatchState = state.match_state
	if m == null or m.phase != MatchState.Phase.PLAY or of(state) == null:
		return "There are no reinforcements to keep back."
	var t: TurnState = state.turn
	if state.pending != null or state.active_roll != null or state.resolution != null or not state.interrupts.is_empty():
		return "Waiting for something to finish first."
	if player != t.player_to_act:
		return "It is player %d's turn to act." % (t.player_to_act + 1)
	if t.active_model_id != -1:
		return "End the activation of model %d first." % t.active_model_id
	for model: ModelState in state.models:
		if model.player == player and model.is_fighter() and not t.has_activated(model.id):
			return "Model %d has still to activate." % model.id
	if not can_bring_in(state, player):
		return "You have no reinforcements to keep back."
	if compulsory(state, player):
		return "%s: every reinforcement must come in this turn (%d left)." % [of(state).label, available(state, player).size()]
	return ""


## `player` ends their turn with reinforcements still off the table (already checked).
static func end_turn(state: GameState, player: int, events: Array[GameEvent]) -> void:
	state.match_state.held_turn[player] = state.turn.turn
	events.append(GameEvent.new(GameEvent.Kind.RESERVES_HELD, player, -1, {"left": state.match_state.reserves[player].size()}))
	TurnFlow.hand_over(state, 1 - player, events)


## At the end of a turn: reinforcements not placed in time are Out of Action (Tunnels).
static func end_of_turn(state: GameState, events: Array[GameEvent]) -> void:
	var split: ReserveRule = of(state)
	if split == null or split.collapse_turn() != state.turn.turn:
		return
	var m: MatchState = state.match_state
	for player: int in 2:
		if m.reserves[player].is_empty():
			continue
		var gone: Array = m.reserves[player].duplicate()
		m.collapsed[player].append_array(gone)
		m.reserves[player].clear()
		m.wave_two[player].clear()
		var names: PackedStringArray = PackedStringArray()
		for entry: Variant in gone:
			names.append(m.warbands[player].entries[int(entry)].name)
		events.append(GameEvent.new(GameEvent.Kind.RESERVES_COLLAPSED, player, -1, {
			"entries": gone, "text": "The tunnel collapses: %s's reinforcements not placed are Out of Action (%s)." % ["Player %d" % (player + 1), ", ".join(names)],
		}))


## Reinforcements off the table, for morale: [extra models, extra Out of Action].
static func morale_counts(state: GameState, player: int) -> Array[int]:
	var m: MatchState = state.match_state
	if m == null:
		return [0, 0]
	return [m.reserves[player].size() + m.collapsed[player].size(), m.collapsed[player].size()]


## Whether `player` still has reinforcements to come (so is not wiped out).
static func waiting(state: GameState, player: int) -> bool:
	var m: MatchState = state.match_state
	return m != null and not m.reserves[player].is_empty()


## Tunnels: why `model` cannot take `action_id` (Dash) in this activation, or "".
static func action_error(state: GameState, model: ModelState, action_id: StringName) -> String:
	if action_id == DASH and state.turn.active_model_id == model.id and state.turn.has_effect(NO_DASH):
		return "A tunnel reinforcement cannot Dash in the activation it comes in."
	return ""
