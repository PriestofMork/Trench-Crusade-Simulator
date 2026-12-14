class_name Deployment
extends RefCounted
## Deployment (rulings 5 to 7 of brief 012; docs/rules/scenarios.md):
## - a scenario with a zone roll-off (Claim No Man's Land): the players roll
##   off and the winner picks a zone; otherwise player 1 takes the first zone;
## - the player with more models places first (a roll-off on a tie), then
##   they alternate, one model at a time, wholly within their own zone, where
##   the model can stop (PlaceModelCommand's check, the end of a move's);
##   when one has placed all, the other places the rest;
## - then, where the scenario allows it, the models whose keywords deploy
##   last (INFILTRATOR) are placed the same way, starting with the player who
##   did not place the last model, each where its keyword allows
##   (Keyword.late_placement_error()) instead of in the zone.
## Placing is a command (DeployModelCommand), undone like any other. When
## every model is placed the game starts: game-start keyword rules, then
## turn 1.


## Right after the match is set up.
static func begin(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	for player: int in 2:
		var warband: Warband = m.warbands[player]
		for index: int in warband.size():
			var unit: Unit = state.rules.units.get_unit(warband.entries[index].unit_id)
			if m.scenario.infiltrators_last and late_entry(unit, warband.entries[index].upgrades) != null:
				m.late[player].append(index)
			else:
				m.to_place[player].append(index)
	if m.scenario.zone_roll_off:
		var decision: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER, "Roll off: the winner picks a deployment zone."
		)
		decision.on_roll_off = _on_zone_roll_off
		TurnFlow.ask(state, decision, events)
		return
	m.zones = [0, 1]
	events.append(GameEvent.new(GameEvent.Kind.ZONE_CHOSEN, 0, -1, {"zones": m.zones.duplicate(), "zone": m.scenario.zones[0].name}))
	continue_setup(state, events)


static func _on_zone_roll_off(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if result.winner == -1:
		var again: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER, "The roll-off is drawn: roll again. The winner picks a deployment zone."
		)
		again.on_roll_off = _on_zone_roll_off
		TurnFlow.ask(state, again, events)
		return
	TurnFlow.ask(state, PendingDecision.new(
		PendingDecision.Kind.CHOOSE_ZONE, result.winner, "Won the roll-off: pick your deployment zone."
	), events)


## Why `player` may not pick zone `zone` now, or "".
static func zone_error(state: GameState, player: int, zone: int) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.CHOOSE_ZONE, player)
	if error != "":
		return error
	if zone < 0 or zone >= mini(state.match_state.scenario.zone_picks, state.match_state.scenario.zones.size()):
		return "There is no zone %d to pick." % zone
	return ""


## Answers CHOOSE_ZONE: `player` deploys in `zone`, the opponent in the other.
static func choose_zone(state: GameState, player: int, zone: int, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	state.pending = null
	m.zones[player] = zone
	m.zones[1 - player] = 1 - zone
	m.zone_winner = player
	events.append(GameEvent.new(GameEvent.Kind.ZONE_CHOSEN, player, -1, {"zones": m.zones.duplicate(), "zone": m.scenario.zones[zone].name}))
	continue_setup(state, events)


## Brief 026: after the zones, the set-up steps a random scenario's
## deployment adds (tunnel markers, splitting the warband), then placing.
static func continue_setup(state: GameState, events: Array[GameEvent]) -> void:
	if state.match_state.scenario.reserve_rule == &"tunnels" and ObjectiveMarkers.ask_tunnel(state, events):
		return
	if Reserves.ask_groups(state, events):
		return
	_begin_placing(state, events)


static func _begin_placing(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	# Brief 026: reinforcements are not placed now.
	var counts: Array[int] = [m.to_place[0].size() + m.late[0].size(), m.to_place[1].size() + m.late[1].size()]
	if counts[0] == 0 and counts[1] == 0:
		_finish(state, events)
		return
	if counts[0] != counts[1]:
		var first: int = 0 if counts[0] > counts[1] else 1
		events.append(GameEvent.new(GameEvent.Kind.DEPLOYMENT_ORDER, first, -1, {
			"reason": "More models (%d against %d): places first." % [counts[first], counts[1 - first]]
		}))
		_ask_deploy(state, first, events)
		return
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER,
		"Both warbands have %d models: roll off. The winner places the first model." % counts[0]
	)
	decision.on_roll_off = _on_order_roll_off
	TurnFlow.ask(state, decision, events)


static func _on_order_roll_off(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if result.winner == -1:
		var again: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER, "The roll-off is drawn: roll again. The winner places the first model."
		)
		again.on_roll_off = _on_order_roll_off
		TurnFlow.ask(state, again, events)
		return
	events.append(GameEvent.new(GameEvent.Kind.DEPLOYMENT_ORDER, result.winner, -1, {"reason": "Won the roll-off: places first."}))
	_ask_deploy(state, result.winner, events)


static func _ask_deploy(state: GameState, player: int, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var left: int = m.stage_entries(player).size()
	var where: String = (
		"anywhere its keyword allows" if m.late_stage
		else "wholly within your zone (%s)" % m.scenario.zones[m.zones[player]].name
	)
	TurnFlow.ask(state, PendingDecision.new(
		PendingDecision.Kind.DEPLOY, player, "Place a model %s (%d left)." % [where, left]
	), events)


## The keyword of `unit` (with `upgrades`: a Trench Mole) that makes it
## deploy last (INFILTRATOR), or null.
static func late_entry(unit: Unit, upgrades: Array[StringName] = []) -> KeywordEntry:
	if unit == null:
		return null
	for entry: KeywordEntry in unit.keywords + unit.upgrade_keywords(upgrades):
		if entry.keyword.deploys_last(entry.value):
			return entry
	return null


## The command that would place `player`'s warband entry `entry` at
## `position` (its unit and items; not yet validated).
static func place_command(state: GameState, player: int, entry: int, position: Vector3) -> PlaceModelCommand:
	var model: Warband.Entry = state.match_state.warbands[player].entries[entry]
	var command: PlaceModelCommand = PlaceModelCommand.for_unit(player, position, model.unit_id, model.items)
	command.upgrade_ids = model.upgrades.duplicate()
	command.ammunition = model.ammunition.duplicate()
	return command


## Why `player` may not place entry `entry` at `position` now, or "".
## Cheap checks first: whose turn, the zone, then where it can stop, and only
## then a late keyword's own check (sight, for INFILTRATOR).
static func deploy_error(state: GameState, player: int, entry: int, position: Vector3) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.DEPLOY, player)
	if error != "":
		return error
	var m: MatchState = state.match_state
	if not m.stage_entries(player).has(entry):
		return "That model is not one of the models to place now."
	var place: PlaceModelCommand = place_command(state, player, entry, position)
	var unit: Unit = state.rules.units.get_unit(m.warbands[player].entries[entry].unit_id)
	if unit != null and not m.late_stage:
		var zone: DeploymentZone = m.scenario.zones[m.zones[player]]
		var base: int = unit.base_for(m.warbands[player].entries[entry].items, state.rules.items)
		if not zone.contains_base(Vector2(position.x, position.z), BaseSizes.radius_inches(base)):
			return "The model must be placed wholly within your deployment zone (%s)." % zone.name
	error = place.validate(state)
	if error != "":
		return error
	if m.late_stage:
		var late: KeywordEntry = late_entry(unit, m.warbands[player].entries[entry].upgrades)
		if late != null:
			var base: int = unit.base_for(m.warbands[player].entries[entry].items, state.rules.items)
			error = late.keyword.late_placement_error(state, player, position, base, late.value)
			if error != "":
				return error
			# Brief 026 (Tunnels): more than 8" from the enemy tunnel marker.
			var split: ReserveRule = Reserves.of(state)
			if split != null:
				error = split.late_placement_error(state, player, position, BaseSizes.radius_inches(base))
				if error != "":
					return error
			# Survey the Land (brief 023): enemy abilities may refuse the spot.
			return Abilities.late_placement_error(state, player, position, base)
	return ""


## Places the model (already checked: deploy_error()) and hands over.
static func deploy(state: GameState, player: int, entry: int, position: Vector3, events: Array[GameEvent]) -> int:
	var m: MatchState = state.match_state
	state.pending = null
	var place: PlaceModelCommand = place_command(state, player, entry, position)
	place.validate(state)
	place.apply(state)
	var model_id: int = place.placed_model_id
	m.stage_entries(player).erase(entry)
	m.placed[model_id] = [player, entry]
	m.last_placer = player
	events.append(GameEvent.new(GameEvent.Kind.MODEL_DEPLOYED, player, model_id, {"entry": entry, "at": position, "late": m.late_stage}))
	Fireteams.on_deployed(state, player, entry, model_id)
	# DEPLOYABLE (brief 023): its carrier's player may set the piece up first.
	if not Deployables.offer(state, state.get_model(model_id), events):
		_next(state, player, events)
	return model_id


## After a deployable piece was set up or skipped: deployment goes on.
static func after_placing(state: GameState, player: int, events: Array[GameEvent]) -> void:
	_next(state, player, events)


static func _next(state: GameState, player: int, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var other: int = 1 - player
	if not m.stage_entries(other).is_empty():
		_ask_deploy(state, other, events)
		return
	if not m.stage_entries(player).is_empty():
		_ask_deploy(state, player, events)
		return
	if not m.late_stage and m.late[0].is_empty() and m.late[1].is_empty():
		_finish(state, events)
		return
	if not m.late_stage and (not m.late[0].is_empty() or not m.late[1].is_empty()):
		m.late_stage = true
		var first: int = 1 - m.last_placer
		if m.late[first].is_empty():
			first = m.last_placer
		events.append(GameEvent.new(GameEvent.Kind.DEPLOYMENT_ORDER, first, -1, {
			"reason": "Models that deploy last: %s places first (did not place the last model)." % ("Player %d" % (first + 1)),
			"late": true,
		}))
		_ask_deploy(state, first, events)
		return
	_finish(state, events)


static func _finish(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.phase = MatchState.Phase.PLAY
	m.late_stage = false
	events.append(GameEvent.new(GameEvent.Kind.DEPLOYMENT_FINISHED))
	Keywords.on_game_start(state, events)
	TurnFlow.start_turn(state, events)
