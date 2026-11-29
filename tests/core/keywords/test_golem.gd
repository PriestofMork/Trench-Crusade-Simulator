extends GutTest
## GOLEM (ruling 5 of brief 010b): an Out of Action result counts as a Down
## result instead, unless the injury roll was a Bloodbath with a total of 9
## or more; its own player never removes its blood markers (REGENERATE
## removes nothing); NEGATE FEAR and NEGATE GAS; with TOUGH too, GOLEM does
## not apply. A converted result is a Down result in full (ruling 8): its
## blood marker, Down on Down, the ledge roll, the activation ending.

const E = GameEvent.Kind
## A gun with no dice of its own, so a shot rolls exactly two attack dice.
static var PLAIN_GUN: Callable = func() -> Weapon:
	return AttackHelper.weapon(&"plain_gun", {"name": "Plain Gun", "tags": ["RANGED(24)", "2-HANDED"]})

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([PLAIN_GUN.call()] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"plain_gun"] as Array[StringName])
	b = AttackHelper.place_full(state, 1, Vector3(14, 0, 10), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"golem")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, a)


func _shoot(faces: Array[int]) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, a, &"shoot", b))


func test_out_of_action_becomes_down() -> void:
	var result: CommandResult = _shoot([6, 5, 6, 6])
	var golem: ModelState = state.get_model(b)
	assert_true(golem.on_table())
	assert_true(golem.down)
	assert_eq(golem.marker_count(Markers.BLOOD), 1, "one blood marker, as for the 7-8 band")
	var applied: GameEvent = AttackHelper.of_kind(result.events, E.INJURY_APPLIED)[0]
	assert_eq(String(applied.data["converted"]), "Golem: Out of Action becomes Down (no Bloodbath of 9+)")
	assert_false(applied.data["out_of_action"])
	assert_true(applied.data["down"])
	assert_eq(AttackHelper.of_kind(result.events, E.MODEL_OUT_OF_ACTION).size(), 0)


func test_with_steadfast_the_converted_down_is_a_minor_hit() -> void:
	# Conversions stack: Out of Action -> Down (GOLEM) -> minor hit (Steadfast).
	state.get_model(b).abilities.append(AbilityRegistry.standard().get_ability(&"steadfast"))
	_shoot([6, 5, 6, 6])
	var golem: ModelState = state.get_model(b)
	assert_true(golem.on_table())
	assert_false(golem.down)
	assert_eq(golem.marker_count(Markers.BLOOD), 1)


func test_other_results_are_left_alone() -> void:
	var result: CommandResult = _shoot([6, 5, 4, 3])
	assert_true(state.get_model(b).down, "a 7 is Down anyway")
	assert_false(AttackHelper.of_kind(result.events, E.INJURY_APPLIED)[0].data.has("converted"))


func test_a_bloodbath_of_nine_or_more_takes_it_out_of_action() -> void:
	state.get_model(b).set_markers(Markers.BLOOD, 6)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 3, 3, 3])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_CHOICE)
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [6, 1] as Array[int])).events
	assert_eq(AttackHelper.rolls_of(events, RollRequest.Kind.INJURY)[0].total, 9)
	assert_false(state.get_model(b).on_table(), "a Bloodbath totalling 9")


func test_a_down_golem_needs_only_three_markers_for_the_bloodbath() -> void:
	var golem: ModelState = state.get_model(b)
	golem.down = true
	golem.set_markers(Markers.BLOOD, 3)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 4, 3, 2])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	state.submit(RollChoiceCommand.new(0, 0, [3, 1] as Array[int]))
	assert_false(golem.on_table())


func test_out_of_action_without_a_bloodbath_on_a_down_golem_is_down_on_down() -> void:
	var golem: ModelState = state.get_model(b)
	golem.down = true
	_shoot([6, 5, 6, 6])
	assert_true(golem.on_table())
	assert_true(golem.down)
	assert_eq(golem.marker_count(Markers.BLOOD), 2, "the band's marker and Down on Down's extra one")


func test_blood_markers_spent_one_by_one_are_no_bloodbath() -> void:
	state.get_model(b).set_markers(Markers.BLOOD, 6)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 6, 6, 6, 6, 6, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [6, 0] as Array[int])).events
	assert_true(AttackHelper.rolls_of(events, RollRequest.Kind.INJURY)[0].total >= 9)
	assert_true(state.get_model(b).on_table(), "+6 dice, but no Bloodbath")


func test_golem_has_negate_fear_and_negate_gas() -> void:
	var golem: ModelState = state.get_model(b)
	assert_true(golem.negates(&"fear"))
	assert_true(golem.negates(&"gas"))
	assert_false(golem.negates(&"fire"))


func test_regenerate_removes_nothing_from_a_golem() -> void:
	var golem: ModelState = state.get_model(b)
	golem.keywords.append(AttackHelper.keyword(&"regenerate", 3))
	golem.set_markers(Markers.BLOOD, 2)
	state.execute(EndActivationCommand.new(0, a))
	assert_eq(state.turn.player_to_act, 1)
	var result: CommandResult = state.submit(BeginActionCommand.new(1, b, &"move"))
	assert_eq(result.error, "")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "no Regenerate prompt")
	assert_eq(golem.marker_count(Markers.BLOOD), 2)
	assert_eq(AttackHelper.of_kind(result.events, E.MARKERS_REMOVED).size(), 0)


func test_with_tough_golem_does_not_apply() -> void:
	var golem: ModelState = state.get_model(b)
	golem.keywords.append(AttackHelper.keyword(&"tough"))
	assert_false(golem.negates(&"fear"), "no GOLEM, so no NEGATE FEAR")
	assert_null(golem.keyword_entry(&"golem"))
	var result: CommandResult = _shoot([6, 5, 6, 6])
	assert_true(golem.down)
	assert_eq(String(AttackHelper.of_kind(result.events, E.INJURY_APPLIED)[0].data["converted"]), "Tough: Out of Action becomes Down")
	assert_eq(golem.spent_keywords, [&"tough"] as Array[StringName])


func test_golem_and_tough_in_data_is_a_warning_not_a_refusal() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Unit = AttackHelper.unit({"tags": ["GOLEM", "TOUGH"]}, errors)
	assert_not_null(profile)
	assert_eq(errors, PackedStringArray())


func test_a_converted_down_next_to_a_ledge_makes_the_ledge_roll() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([PLAIN_GUN.call()] as Array[Weapon])
	AttackHelper.piece(state, Vector2(20, 20), Vector3(6, 3, 6))
	a = AttackHelper.place(state, 0, Vector3(17.7, 3, 20), [&"plain_gun"] as Array[StringName])
	b = AttackHelper.place_full(state, 1, Vector3(22.2, 3, 20), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"golem")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, a)
	var result: CommandResult = _shoot([6, 5, 6, 6, 6, 6])
	assert_eq(AttackHelper.of_kind(result.events, E.LEDGE_ROLL).size(), 1, "the converted Down goes through the Down step")
	assert_false(state.get_model(b).down, "not before the ledge roll")
	# The ledge roll asks about the blood marker the Down result placed.
	AttackHelper.spend_nothing(state)
	assert_true(state.get_model(b).down)
	assert_true(state.get_model(b).on_table())


func test_a_converted_down_in_its_own_activation_ends_it() -> void:
	state = GameState.new(1)
	var golem: int = AttackHelper.place_full(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"golem")] as Array[KeywordEntry])
	var enemy: int = AttackHelper.place(state, 1, Vector3(11.3, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, golem)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 6, 6])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, golem, &"retreat"))
	assert_eq(result.error, "")
	assert_true(state.get_model(golem).down)
	assert_true(state.get_model(golem).on_table())
	var ended: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ACTIVATION_ENDED)
	assert_eq(ended.size(), 1)
	assert_eq(String(ended[0].data["reason"]), "went Down")
	assert_null(state.pending if state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE else null, "no retreat move")
	assert_eq(state.get_model(enemy).marker_count(Markers.BLOOD), 0)
