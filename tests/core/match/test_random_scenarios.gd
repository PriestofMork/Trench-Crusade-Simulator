extends GutTest
## Brief 026: random scenarios: the roller, the six deployments' zones,
## splitting the warband, reinforcements, game length, Take and Hold,
## Attritional Battle VP and saving a rolled scenario.

const RANDOM: String = "res://data/scenarios/random.json"
const DEEDS: Array = ["risk_it_all", "killer_instinct", "reaper", "head_hunter"]
## Where each player's tunnel marker goes (player 1's in the east half,
## player 2's in the west half), clear of the test map's terrain.
const TUNNEL_SPOTS: Array[Vector2] = [Vector2(28, 15), Vector2(20, 33)]
const MARKER_SPOTS: Array[Vector2] = [Vector2(19, 14), Vector2(29, 14), Vector2(19, 34), Vector2(29, 34), Vector2(24, 7), Vector2(24, 41)]

var state: GameState


func _units(count: int) -> Array:
	var list: Array = []
	for i: int in count:
		list.append("drill_trooper")
	return list


## A random match of `deployment` and `victory`, its parts picked by hand and
## confirmed by both players (set-up waits on its first step).
func _start(deployment: String, victory: String, units: Array = [], other: Array = [], seed_value: int = 3) -> GameState:
	if units.is_empty():
		units = _units(4)
	if other.is_empty():
		other = units
	state = MatchHelper.start(RANDOM, MatchHelper.warband(units), MatchHelper.warband(other), seed_value)
	MatchHelper.run(state, PickScenarioPartCommand.new(0, "deployment", deployment))
	MatchHelper.run(state, PickScenarioPartCommand.new(0, "battlefield", "no_mans_land"))
	MatchHelper.run(state, PickScenarioPartCommand.new(0, "victory", victory))
	for i: int in 4:
		MatchHelper.run(state, PickScenarioPartCommand.new(0, "deed%d" % i, DEEDS[i]))
	MatchHelper.run(state, ConfirmScenarioCommand.new(0, state.match_state.parts))
	MatchHelper.run(state, ConfirmScenarioCommand.new(1, state.match_state.parts))
	return state


## Answers set-up (roll-offs, zones: each player its own index, markers,
## groups: `second` per player, none: stop there; deployment) up to the first turn.
func _set_up(second: Array = [], shift_z: float = 0.0) -> void:
	var used: Array[int] = [0, 0]
	var markers: int = 0
	for guard: int in 100:
		var pending: PendingDecision = state.pending
		if pending == null:
			return
		match pending.kind:
			PendingDecision.Kind.ROLL_OFF:
				if state.turn.turn > 0:
					return
				MatchHelper.run(state, RollOffCommand.new(0))
			PendingDecision.Kind.CHOOSE_ZONE:
				MatchHelper.run(state, ChooseZoneCommand.new(pending.player, pending.player))
			PendingDecision.Kind.PLACE_MARKER:
				var at: Vector2 = TUNNEL_SPOTS[pending.player] if pending.action_id == ObjectiveMarkers.TUNNEL else MARKER_SPOTS[markers]
				markers += 1 if pending.action_id == ObjectiveMarkers.OBJECTIVE else 0
				MatchHelper.run(state, PlaceMarkerCommand.new(pending.player, at.x, at.y))
			PendingDecision.Kind.SPLIT_WARBAND:
				if second.is_empty():
					return
				var player: int = 0 if not state.match_state.groups_set[0] else 1
				var list: Array[int] = []
				list.assign(second[player])
				MatchHelper.run(state, SetGroupsCommand.new(player, list))
			PendingDecision.Kind.DEPLOY:
				var player: int = pending.player
				var spots: Array[Vector3] = MatchHelper.WEST if player == 0 else MatchHelper.EAST
				MatchHelper.run(state, DeployModelCommand.new(player, state.match_state.stage_entries(player)[0], spots[used[player]] + Vector3(0, 0, shift_z)))
				used[player] += 1
			_:
				return


func test_the_roller_rolls_again_for_unbuilt_victory_conditions_and_repeated_deeds() -> void:
	state = MatchHelper.start(RANDOM, MatchHelper.warband(_units(2)), MatchHelper.warband(_units(2)))
	assert_eq(state.match_state.phase, MatchState.Phase.SCENARIO)
	# Deployment 5, battlefield 4, victory 3 (not built) then 1, deeds A 1, 1 (repeat), 3; B 2, 6.
	state.dice = AttackHelper.LoadedDice.new([5, 4, 3, 1, 1, 1, 3, 2, 6])
	MatchHelper.run(state, RollScenarioPartCommand.new(0, "all"))
	var parts: Dictionary = state.match_state.parts
	assert_eq(parts["deployment"], "chance_encounter")
	assert_eq(parts["battlefield"], "decimated_ruins")
	assert_eq(parts["victory"], "attritional_battle")
	assert_eq(parts["deeds"], ["risk_it_all", "killer_instinct", "reaper", "head_hunter"])
	assert_string_contains(String(state.match_state.part_notes["victory"]), "not built yet")
	assert_eq(MatchHelper.of_kind(state.last_events, GameEvent.Kind.ROLL_RESOLVED).size(), 9, "every roll is shown")
	assert_ne(RollScenarioPartCommand.new(1, "all").validate(state), "", "only player 1 (the host) rolls")
	assert_ne(PickScenarioPartCommand.new(0, "victory", "breakthrough").validate(state), "", "not built: greyed out")


func test_zone_shapes_of_the_six_deployments() -> void:
	var inside: Dictionary = {
		"standard": [[0, Vector2(6, 40), true], [0, Vector2(13, 24), false]],
		"flank_attack": [[0, Vector2(6, 10), true], [0, Vector2(6, 30), false], [1, Vector2(42, 40), true], [1, Vector2(42, 10), false]],
		"tunnels": [[1, Vector2(40, 2), true], [1, Vector2(35, 2), false]],
		"fog_of_war": [[2, Vector2(24, 6), true], [2, Vector2(6, 6), false], [0, Vector2(6, 24), true], [0, Vector2(6, 6), false]],
		"chance_encounter": [[0, Vector2(8.5, 24), true], [0, Vector2(9.5, 24), false]],
		"long_distance": [[0, Vector2(2, 2), true], [0, Vector2(5, 5), false], [1, Vector2(46, 46), true], [1, Vector2(43, 43), false]],
	}
	for id: String in inside:
		var parts: Dictionary = {"deployment": id, "battlefield": "trench_lines", "victory": "take_and_hold", "deeds": DEEDS}
		var scenario: Scenario = RandomScenario.build(parts, PackedStringArray())
		assert_eq(scenario.zones.size(), 4 if id == "fog_of_war" else 2, id)
		for check: Array in inside[id]:
			assert_eq(scenario.zones[check[0]].contains_point(check[1]), check[2], "%s zone %d at %s" % [id, check[0], check[1]])


func test_group_rules() -> void:
	_start("tunnels", "attritional_battle", _units(5))
	_set_up()
	assert_eq(state.pending.kind, PendingDecision.Kind.SPLIT_WARBAND)
	assert_ne(SetGroupsCommand.new(0, [0, 1, 2] as Array[int]).validate(state), "", "Tunnels: the odd model goes in the first group")
	assert_eq(SetGroupsCommand.new(0, [0, 1] as Array[int]).validate(state), "")
	_start("chance_encounter", "attritional_battle", _units(5))
	_set_up()
	assert_ne(SetGroupsCommand.new(0, [0, 1] as Array[int]).validate(state), "", "Chance Encounter: the odd model goes in the second group")
	assert_eq(SetGroupsCommand.new(0, [0, 1, 2] as Array[int]).validate(state), "")
	_start("fog_of_war", "attritional_battle", ["bulwark", "drill_trooper", "drill_trooper", "drill_trooper", "drill_trooper"])
	_set_up()
	assert_ne(SetGroupsCommand.new(0, [0] as Array[int]).validate(state), "", "a 40mm base must start on the table")
	assert_ne(SetGroupsCommand.new(0, [2, 3, 4] as Array[int]).validate(state), "", "the starting group must have more models")
	assert_eq(SetGroupsCommand.new(0, [3, 4] as Array[int]).validate(state), "")


## A Tunnels match with each side's entries 2 and 3 in the tunnel group, turn 1 under way.
func _tunnels_in_turn_one() -> void:
	_start("tunnels", "attritional_battle")
	_set_up([[2, 3], [2, 3]])
	MatchHelper.choose_first(state, 0)


func test_reinforcement_placement_and_no_dash() -> void:
	_tunnels_in_turn_one()
	assert_eq(state.turn.player_to_act, 0)
	MatchHelper.run(state, ActivateReserveCommand.new(0, 2))
	assert_eq(state.pending.kind, PendingDecision.Kind.PLACE_RESERVE)
	assert_string_contains(PlaceReserveCommand.new(0, Vector3(28, 0, 27)).validate(state), "within 6\"")
	var spot: Vector3 = _clear_spot(Vector2(28, 15))
	var result: CommandResult = MatchHelper.run(state, PlaceReserveCommand.new(0, spot))
	var id: int = int(MatchHelper.of_kind(result.events, GameEvent.Kind.MODEL_DEPLOYED)[0].model_id)
	assert_eq(state.turn.active_model_id, id, "its activation goes on")
	assert_string_contains(BeginActionCommand.new(0, id, &"dash").validate(state), "cannot Dash")
	assert_eq(BeginActionCommand.new(0, id, &"move").validate(state), "")


## Plays the turn under way: every model on the table ends its activation,
## and a player with only reinforcements left keeps them back.
func _end_turn() -> void:
	var turn: int = state.turn.turn
	for guard: int in 100:
		if state.turn.turn != turn or state.match_state.is_finished():
			return
		var pending: PendingDecision = state.pending
		var t: TurnState = state.turn
		if pending != null:
			match pending.kind:
				PendingDecision.Kind.ROLL_OFF:
					MatchHelper.run(state, RollOffCommand.new(0))
				PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
					MatchHelper.run(state, ChooseFirstPlayerCommand.new(pending.player, 0))
				PendingDecision.Kind.MORALE_CHOICE:
					MatchHelper.run(state, MoraleChoiceCommand.new(pending.player, false))
				_:
					return
			continue
		if t.active_model_id != -1:
			MatchHelper.run(state, EndActivationCommand.new(t.player_to_act, t.active_model_id))
			continue
		var next: int = -1
		for model: ModelState in state.models_on_table():
			if model.player == t.player_to_act and not t.has_activated(model.id):
				next = model.id
				break
		if next != -1:
			MatchHelper.run(state, EndActivationCommand.new(t.player_to_act, next))
		else:
			MatchHelper.run(state, EndTurnCommand.new(t.player_to_act))


## A spot near `around` where the pending reinforcement may go.
func _clear_spot(around: Vector2) -> Vector3:
	for r: float in [3.0, 4.0, 5.0]:
		for step: int in 16:
			var p: Vector2 = around + Vector2.from_angle(TAU * step / 16.0) * r
			if PlaceReserveCommand.new(state.pending.player, Vector3(p.x, 0, p.y)).validate(state) == "":
				return Vector3(p.x, 0, p.y)
	fail_test("no clear spot")
	return Vector3.ZERO


func test_tunnels_collapse_at_the_end_of_turn_three() -> void:
	_tunnels_in_turn_one()
	for turn: int in 3:
		_end_turn()
	MatchHelper.choose_first(state, 0)
	var m: MatchState = state.match_state
	assert_eq(state.turn.turn, 4)
	assert_eq(m.reserves, [[], []] as Array[Array])
	assert_eq(m.collapsed[0], [2, 3])
	assert_eq(MatchHelper.of_kind(state.last_events, GameEvent.Kind.RESERVES_COLLAPSED).size(), 0, "the lines came at the end of turn 3")
	assert_string_contains(Morale.reason(state, 0), "2 of 4 Down or Out of Action", "they count as Out of Action")


func test_fog_of_war_compulsory_reinforcements_and_the_zone_roll() -> void:
	_start("fog_of_war", "attritional_battle")
	_set_up([[3], [3]], 16.0)
	MatchHelper.choose_first(state, 0)
	# Player 1 activates everything on the table, then must bring the last one in.
	for guard: int in 10:
		var t: TurnState = state.turn
		if t.player_to_act < 0 or state.pending != null:
			break
		var next: int = -1
		for model: ModelState in state.models_on_table():
			if model.player == t.player_to_act and not t.has_activated(model.id):
				next = model.id
				break
		if next == -1:
			break
		MatchHelper.run(state, EndActivationCommand.new(t.player_to_act, next))
	var player: int = state.turn.player_to_act
	assert_string_contains(EndTurnCommand.new(player).validate(state), "must come in this turn")
	state.dice = AttackHelper.LoadedDice.new([3])
	MatchHelper.run(state, ActivateReserveCommand.new(player, 3))
	assert_eq(state.pending.kind, PendingDecision.Kind.PLACE_RESERVE)
	assert_eq(state.match_state.scenario.zones[state.pending.zone].name, "East", "3: East")
	assert_ne(PlaceReserveCommand.new(player, Vector3(44, 0, 20)).validate(state), "", "not touching the edge")
	assert_eq(PlaceReserveCommand.new(player, Vector3(48 - 0.63, 0, 20)).validate(state), "")


func test_the_end_of_turn_five_roll_ends_the_game_on_one_or_two() -> void:
	for roll: int in [2, 3]:
		_start("standard", "attritional_battle", _units(2))
		_set_up()
		MatchHelper.choose_first(state, 0)
		state.turn.turn = 5
		state.dice = AttackHelper.LoadedDice.new([roll])
		MatchHelper.end_turn(state)
		assert_eq(state.match_state.end_roll, roll)
		assert_eq(state.match_state.is_finished(), roll <= 2, "roll %d" % roll)


func test_take_and_hold_markers_control_and_scoring() -> void:
	_start("standard", "take_and_hold", _units(2))
	while state.pending.kind == PendingDecision.Kind.ROLL_OFF:
		MatchHelper.run(state, RollOffCommand.new(0))
	var player: int = state.pending.player
	assert_eq(state.pending.kind, PendingDecision.Kind.PLACE_MARKER)
	assert_string_contains(PlaceMarkerCommand.new(player, 24, 5).validate(state), "table edge")
	assert_string_contains(PlaceMarkerCommand.new(player, 18, 24).validate(state), "deployment zones")
	MatchHelper.run(state, PlaceMarkerCommand.new(player, 24, 24))
	assert_string_contains(PlaceMarkerCommand.new(1 - player, 24, 30).validate(state), "other markers")
	_set_up()
	var m: MatchState = state.match_state
	assert_eq(m.markers.size() + m.markers_dropped, 6)
	MatchHelper.choose_first(state, 0)
	# Model 1 of player 1 next to marker 0 (24, 24): it controls it.
	var mine: ModelState = state.get_model(MatchHelper.ids_of(state, 0)[0])
	mine.position = Vector3(24, 0, 25.4)
	assert_eq(ObjectiveMarkers.controller(state, 0), 0)
	var theirs: ModelState = state.get_model(MatchHelper.ids_of(state, 1)[0])
	theirs.position = Vector3(24, 0, 22.6)
	theirs.down = true
	assert_eq(ObjectiveMarkers.controller(state, 0), -1, "one each (Down counts): nobody")
	theirs.position = Vector3(45, 0, 2)
	var source: TakeAndHoldVp = m.scenario.vp_sources[0] as TakeAndHoldVp
	var events: Array[GameEvent] = []
	state.turn.turn = 2
	source.end_of_turn(state, m, events)
	assert_eq(m.vp, [0, 0] as Array[int], "no VP at the end of turn 2")
	state.turn.turn = 3
	source.end_of_turn(state, m, events)
	assert_eq(m.vp, [3, 0] as Array[int])
	source.end_of_game(state, m, events)
	assert_eq(m.vp, [8, 0] as Array[int])


func test_attritional_vp_is_the_full_cost_rounded_up() -> void:
	assert_eq(AttritionalVp.vp_of(35, 0), 4)
	assert_eq(AttritionalVp.vp_of(40, 1), 5)
	assert_eq(AttritionalVp.vp_of(0, 4), 2)
	var errors: PackedStringArray = PackedStringArray()
	var rules: Ruleset = Ruleset.standard()
	var warband: Warband = Warband.load_file("res://data/private/warbands/heretic_legion_test.json", rules.units, rules.items, errors)
	var check: WarbandCheck = WarbandCheck.run(warband, rules.units, rules.items)
	assert_gt(check.models[4].ducats, check.models[5].ducats + 9, "the Legionnaire upgrade is part of the cost")
	_start("standard", "attritional_battle", _units(2))
	var source: AttritionalVp = state.match_state.scenario.vp_sources[0] as AttritionalVp
	assert_eq(source.vp_for(state, warband, 4), AttritionalVp.vp_of(check.models[4].ducats, check.models[4].glory))


func test_a_rolled_scenario_survives_save_and_load() -> void:
	_start("tunnels", "take_and_hold")
	_set_up([[2, 3], [2, 3]])
	var errors: PackedStringArray = PackedStringArray()
	var copy: GameState = MatchRecord.build(JSON.parse_string(JSON.stringify(MatchRecord.of(state))), errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(copy.match_state.scenario.name, "Tunnels: Take and Hold")
	assert_eq(StateHash.of(copy), StateHash.of(state))
