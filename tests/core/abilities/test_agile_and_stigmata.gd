extends GutTest
## Agile (ruling 8 of brief 011): +1 die on climb, jump and Dash rolls and no
## others. Blessed Stigmata (ruling 9): each blood marker REGENERATE removes
## gives one blessing marker (cap 6); nothing without REGENERATE. The ability
## registry (ruling 6): unknown abilities are refused. Invented units only
## (Lantern Runner: Agile, Blessed Stigmata, REGENERATE (2)).

const E = GameEvent.Kind
const R25: float = 0.49212598

var state: GameState
var runner: int
var plain: int


func before_each() -> void:
	state = GameState.new(1)
	runner = _put(0, &"lantern_runner", [&"hook_blade"] as Array[StringName], Vector3(12, 0, 16))
	plain = _put(0, &"drill_trooper", [&"hook_blade"] as Array[StringName], Vector3(30, 0, 30))
	_put(1, &"drill_trooper", [&"hook_blade"] as Array[StringName], Vector3(40, 0, 40))


func _put(player: int, unit_id: StringName, items: Array[StringName], pos: Vector3) -> int:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(player, pos, unit_id, items)
	assert_eq(state.execute(place), "")
	return place.placed_model_id


func _agile(request: RollRequest) -> RollModifier:
	return AttackHelper.modifier(RollPipeline.modifiers_for(state, request), &"agile")


func _move_roll(model_id: int, kind: StringName, action: StringName = &"move") -> RollRequest:
	var request: RollRequest = RollRequest.success(0, model_id, action, true, String(kind).capitalize())
	request.context = {MoveExecution.MOVE_ROLL: kind}
	return request


# --- Agile ---------------------------------------------------------------------


func test_agile_on_climb_jump_and_dash_rolls() -> void:
	for kind: StringName in [&"climb", &"jump"]:
		var modifier: RollModifier = _agile(_move_roll(runner, kind))
		assert_not_null(modifier, String(kind))
		assert_eq(modifier.dice, 1)
		assert_eq(modifier.label, "Agile")
	assert_not_null(_agile(_move_roll(runner, &"climb", &"dash")), "a climb during a Dash")
	assert_not_null(_agile(_move_roll(runner, &"jump", &"charge")), "a jump during a charge")
	assert_not_null(_agile(RollRequest.success(0, runner, &"dash", true, "Dash")), "the Dash roll")


func test_agile_not_on_other_rolls() -> void:
	assert_null(_agile(RollRequest.success(0, runner, &"", false, "Ledge roll")), "a ledge roll")
	var target: ModelState = state.get_model(plain)
	assert_null(_agile(Attacks.attack_request(state, state.get_model(runner), target, 0, Attacks.MELEE)), "an attack")
	assert_null(_agile(RollRequest.injury(0, plain, runner)), "an injury roll")
	assert_null(_agile(_move_roll(plain, &"climb")), "a model without Agile")
	assert_null(_agile(RollRequest.success(0, plain, &"dash", true, "Dash")))


func test_agile_in_a_real_dash_and_climb() -> void:
	state.execute(PlaceTerrainCommand.new(Vector2(12, 12), Vector3(4, 4, 4)))
	TurnHelper.ready_to_act(state, runner)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6, 6, 6, 6, 6])
	var dash: CommandResult = state.submit(BeginActionCommand.new(0, runner, &"dash"))
	assert_eq(dash.error, "")
	var requested: GameEvent = AttackHelper.of_kind(dash.events, E.ROLL_REQUESTED)[0]
	assert_not_null(AttackHelper.modifier(requested.roll.modifiers, &"agile"), "the Dash roll in the tray")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
	# Then climb the 4" block (a sheer climb, risky) with the Dash's move.
	var climb: Array[Vector3] = [Vector3(12, 0, 14 + R25), Vector3(12, 4, 14), Vector3(12, 4, 13)]
	var moved: CommandResult = state.submit(MoveCommand.new(0, runner, climb))
	assert_eq(moved.error, "")
	var climb_roll: GameEvent = AttackHelper.of_kind(moved.events, E.ROLL_REQUESTED)[0]
	assert_eq(climb_roll.roll.request.context[MoveExecution.MOVE_ROLL], &"climb")
	assert_not_null(AttackHelper.modifier(climb_roll.roll.modifiers, &"agile"), "the climb roll")


# --- Blessed Stigmata ----------------------------------------------------------


func test_each_blood_marker_regenerate_removes_gives_a_blessing_marker() -> void:
	state.get_model(runner).set_markers(Markers.BLOOD, 3)
	TurnHelper.ready_to_act(state, runner)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, runner, &"move"))
	assert_eq(result.error, "")
	var model: ModelState = state.get_model(runner)
	assert_eq(model.marker_count(Markers.BLOOD), 1, "Regenerate (2) removed two")
	assert_eq(model.marker_count(Markers.BLESSING), 2, "one blessing marker each")
	var gained: Array[GameEvent] = AttackHelper.of_kind(result.events, E.MARKERS_GAINED)
	assert_eq(gained.size(), 1)
	assert_eq(String(gained[0].data["reason"]), "Blessed Stigmata")
	assert_eq(gained[0].data["ability"], &"blessed_stigmata")
	var kinds: Array = result.events.map(func(event: GameEvent) -> GameEvent.Kind: return event.kind)
	assert_lt(kinds.find(E.MARKERS_REMOVED), kinds.find(E.MARKERS_GAINED), "after Regenerate")


func test_blessed_stigmata_stops_at_the_cap() -> void:
	var model: ModelState = state.get_model(runner)
	model.set_markers(Markers.BLOOD, 2)
	model.set_markers(Markers.BLESSING, 5)
	TurnHelper.ready_to_act(state, runner)
	state.execute(BeginActionCommand.new(0, runner, &"move"))
	assert_eq(model.marker_count(Markers.BLESSING), 6)


func test_nothing_without_regenerate() -> void:
	var units: UnitCatalog = UnitCatalog.new()
	for id: StringName in state.rules.units.ids():
		units.add(state.rules.units.get_unit(id))
	units.add(AttackHelper.unit({"abilities": ["blessed_stigmata"]}))
	state.rules.units = units
	var stigmata: int = _put(0, &"test_unit", [&"hook_blade"] as Array[StringName], Vector3(20, 0, 20))
	state.get_model(stigmata).set_markers(Markers.BLOOD, 3)
	TurnHelper.ready_to_act(state, stigmata)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, stigmata, &"move"))
	assert_eq(result.error, "")
	assert_eq(state.get_model(stigmata).marker_count(Markers.BLOOD), 3)
	assert_eq(state.get_model(stigmata).marker_count(Markers.BLESSING), 0)
	assert_eq(AttackHelper.of_kind(result.events, E.MARKERS_GAINED).size(), 0)


func test_nothing_for_blood_markers_removed_another_way() -> void:
	var model: ModelState = state.get_model(runner)
	Abilities.on_markers_removed(state, model, Markers.BLOOD, 2, &"some_other_rule", [] as Array[GameEvent])
	Abilities.on_markers_removed(state, model, Markers.INFECTION, 2, &"regenerate", [] as Array[GameEvent])
	assert_eq(model.marker_count(Markers.BLESSING), 0)


# --- The registry --------------------------------------------------------------


func test_the_registry_knows_the_three_abilities() -> void:
	var registry: AbilityRegistry = AbilityRegistry.standard()
	for id: StringName in [&"agile", &"aim", &"blessed_stigmata"]:
		assert_true(registry.has(id), "brief 013 added more")
	for id: StringName in registry.ids():
		assert_ne(registry.get_ability(id).meaning, "", "a rule text for the panel's hover")
	var errors: PackedStringArray = PackedStringArray()
	assert_eq(registry.parse(["levitate"], "unit", errors), [] as Array[Ability])
	assert_eq(errors, PackedStringArray(["unit: unknown ability 'levitate'."]))
