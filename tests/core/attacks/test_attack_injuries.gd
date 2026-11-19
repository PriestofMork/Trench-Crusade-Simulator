extends GutTest
## What a hit does (rulings 10 to 13 of brief 009): criticals, the injury
## roll with Armour taken off after the dice (at most 3), the bands, Down on
## Down, melee against a Down target, the ledge roll, Bloodbath (up to 4
## kept dice) and Out of Action.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"snub_pistol", &"hook_blade"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(14, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _model(id: int) -> ModelState:
	return state.get_model(id)


func _shoot(faces: Array[int]) -> Array[GameEvent]:
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b))
	assert_eq(result.error, "")
	return result.events


func _injury(events: Array[GameEvent]) -> RollResult:
	for result: RollResult in AttackHelper.results(events):
		if result.request.kind == RollRequest.Kind.INJURY:
			return result
	return null


func test_a_critical_gives_plus_one_die_on_the_injury_roll() -> void:
	var injury: RollResult = _injury(_shoot([6, 6, 1, 1, 1]))
	assert_true(injury.request.context[Attacks.CRITICAL])
	assert_eq(AttackHelper.sources(injury.modifiers), [&"critical"] as Array[StringName])
	assert_eq(injury.dice.size(), 3, "2d6 at +1: three dice, the highest two kept")


func test_eleven_is_no_critical() -> void:
	var injury: RollResult = _injury(_shoot([6, 5, 1, 1]))
	assert_false(injury.request.context[Attacks.CRITICAL])
	assert_eq(injury.modifiers.size(), 0)


func test_armour_is_taken_off_after_the_dice() -> void:
	_model(b).armour = 2
	# A critical: three injury dice, 6 and 5 kept (11), minus Armour 2: 9.
	var injury: RollResult = _injury(_shoot([6, 6, 6, 5, 1]))
	assert_eq(injury.dice_total, 11)
	assert_eq(injury.total, 9)
	assert_true(_model(b).out_of_action)


func test_armour_counts_at_most_three() -> void:
	_model(b).armour = 5
	var injury: RollResult = _injury(_shoot([6, 5, 6, 5]))
	assert_eq(injury.dice_total, 11)
	assert_eq(injury.total, 8, "11 - 3")
	var armour: RollModifier = injury.modifiers[0]
	assert_eq(armour.source, &"armour")
	assert_eq(armour.total, -3)
	assert_eq(armour.dice, 0, "not a dice modifier")
	assert_true(_model(b).down, "7-8: Down")
	assert_eq(_model(b).marker_count(Markers.BLOOD), 1)


func test_a_total_of_one_or_less_after_armour_has_no_effect() -> void:
	# Ruling 24 of brief 010: no effect, not even a blood marker.
	_model(b).armour = 3
	var injury: RollResult = _injury(_shoot([6, 5, 1, 1]))
	assert_eq(injury.total, -1)
	assert_eq(_model(b).marker_count(Markers.BLOOD), 0)
	assert_false(_model(b).down)
	state.undo()
	_model(b).armour = 2
	injury = _injury(_shoot([6, 5, 1, 2]))
	assert_eq(injury.total, 1, "1 or less")
	assert_eq(_model(b).marker_count(Markers.BLOOD), 0)
	state.undo()
	injury = _injury(_shoot([6, 5, 2, 2]))
	assert_eq(injury.total, 2, "2 is one blood marker")
	assert_eq(_model(b).marker_count(Markers.BLOOD), 1)


func test_the_bands() -> void:
	_injury(_shoot([6, 5, 3, 3]))
	assert_eq(_model(b).marker_count(Markers.BLOOD), 1, "6: one blood marker")
	assert_false(_model(b).down)
	state.undo()
	_injury(_shoot([6, 5, 4, 4]))
	assert_true(_model(b).down, "8: Down")
	state.undo()
	_injury(_shoot([6, 5, 5, 4]))
	assert_true(_model(b).out_of_action, "9: Out of Action")


func test_down_on_down_places_an_extra_blood_marker() -> void:
	_model(b).down = true
	_injury(_shoot([6, 5, 4, 3]))
	assert_true(_model(b).down)
	assert_eq(_model(b).marker_count(Markers.BLOOD), 2)


func test_melee_against_a_down_target_gets_plus_one_die() -> void:
	_model(b).position = Vector3(10 + 2 * R32 + 0.5, 0, 10)
	_model(b).down = true
	state.dice = AttackHelper.LoadedDice.new([6, 5, 1, 1, 1])
	var events: Array[GameEvent] = state.submit(BeginActionCommand.new(0, a, &"fight")).events
	var injury: RollResult = _injury(events)
	assert_eq(AttackHelper.sources(injury.modifiers), [&"melee_against_down"] as Array[StringName])
	assert_eq(injury.dice.size(), 3)


func test_a_ranged_attack_against_a_down_target_gets_nothing_extra() -> void:
	_model(b).down = true
	var injury: RollResult = _injury(_shoot([6, 5, 1, 1]))
	assert_eq(injury.modifiers.size(), 0)


func test_a_down_result_next_to_a_ledge_makes_the_ledge_roll() -> void:
	AttackHelper.piece(state, Vector2(20, 20), Vector3(4, 3, 4))
	var attacker: int = AttackHelper.place(state, 0, Vector3(19.9, 3, 20), [&"hook_blade"] as Array[StringName])
	var target: int = AttackHelper.place(state, 1, Vector3(19.9 + 2 * R32 + 0.04, 3, 20), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, attacker)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 4, 3, 6, 6])
	var events: Array[GameEvent] = state.submit(BeginActionCommand.new(0, attacker, &"fight")).events
	events.append_array(AttackHelper.spend_nothing(state))
	assert_false(AttackHelper.sources(AttackHelper.results(events)[0].modifiers).has(&"defended_obstacle"), "the block they stand on is no obstacle")
	assert_eq(AttackHelper.of_kind(events, E.LEDGE_ROLL).size(), 1, "the ledge roll, before going Down")
	assert_true(_model(target).down)
	assert_null(state.resolution)
	assert_true(state.interrupts.is_empty())


# Bloodbath (ruling 12): 6 markers on a standing target, 3 on a Down one, for
# one more kept die; offered with the blood markers on attacks' injury rolls.

func _bloodbath_prompt(faces: Array[int]) -> PendingDecision:
	state.dice = AttackHelper.LoadedDice.new(faces)
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	return state.pending


func test_bloodbath_on_a_standing_target_takes_six() -> void:
	_model(b).set_markers(Markers.BLOOD, 6)
	var pending: PendingDecision = _bloodbath_prompt([6, 5, 1, 1, 1])
	assert_eq(pending.kind, PendingDecision.Kind.ROLL_CHOICE)
	assert_eq(pending.player, 0, "the attacker's player")
	var keys: Array[StringName] = []
	for option: RollChoice.Option in pending.choice.options:
		keys.append(option.key)
	assert_eq(keys, [&"blood", &"bloodbath"] as Array[StringName])
	assert_ne(state.execute(RollChoiceCommand.new(0, 0, [5, 1] as Array[int])), "", "a Bloodbath takes 6")
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [6, 1] as Array[int])).events
	var injury: RollResult = _injury(events)
	assert_eq(injury.dice_kept, 3, "3d6")
	assert_eq(injury.dice.size(), 3, "no extra dice: the six markers went to the Bloodbath")
	assert_eq(AttackHelper.sources(injury.modifiers), [&"bloodbath"] as Array[StringName])
	assert_eq(_model(b).marker_count(Markers.BLOOD), 1, "the markers are spent; the roll of 3 placed one")


func test_bloodbath_on_a_down_target_takes_three() -> void:
	_model(b).down = true
	_model(b).set_markers(Markers.BLOOD, 3)
	var pending: PendingDecision = _bloodbath_prompt([6, 5, 1, 1, 1])
	assert_eq(pending.choice.options.size(), 2)
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [3, 1] as Array[int])).events
	assert_eq(_injury(events).dice_kept, 3)


func test_no_bloodbath_without_enough_markers() -> void:
	_model(b).set_markers(Markers.BLOOD, 5)
	var pending: PendingDecision = _bloodbath_prompt([6, 5, 1, 1, 1, 1, 1, 1])
	assert_eq(pending.choice.options.size(), 1, "blood markers only")


func test_bloodbath_counts_infection_and_extra_markers_add_dice() -> void:
	_model(b).set_markers(Markers.BLOOD, 5)
	_model(b).set_markers(Markers.INFECTION, 3)
	var pending: PendingDecision = _bloodbath_prompt([6, 5, 1, 1, 1, 1, 1])
	assert_eq(pending.choice.options.size(), 3)
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [5, 3, 1] as Array[int])).events
	var injury: RollResult = _injury(events)
	assert_eq(injury.dice_kept, 3)
	assert_eq(injury.dice.size(), 5, "8 markers: 6 for the Bloodbath, 2 for +2 dice")
	assert_eq(_model(b).marker_count(Markers.INFECTION), 0)


func test_no_bloodbath_on_a_fall() -> void:
	_model(b).set_markers(Markers.BLOOD, 6)
	var request: RollRequest = Falling.injury_request(_model(b), 4.0, "falling 4\"")
	var events: Array[GameEvent] = []
	RollPipeline.start(state, request, events)
	assert_eq(state.pending.choice.options.size(), 1, "only on attacks")


func test_the_roll_system_keeps_up_to_four_dice() -> void:
	var request: RollRequest = RollRequest.injury(0, -1, b)
	var two_more: Array[RollModifier] = [RollModifier.kept_dice("one", 1), RollModifier.kept_dice("two", 1), RollModifier.new("plus", 1)]
	var result: RollResult = RollResolver.resolve(request, two_more, Dice.new(5))
	assert_eq(result.dice_kept, 4)
	assert_eq(result.dice.size(), 5)
	assert_eq(result.kept_dice().size(), 4)


# Out of Action (ruling 13): off the table, kept in the state.

func test_out_of_action_is_removed_from_sight_targeting_melee_and_activations() -> void:
	var near: int = AttackHelper.place(state, 0, Vector3(14, 0, 10 + 2 * R32 + 0.5), [&"hook_blade"] as Array[StringName])
	assert_true(MeleeZone.in_melee(state, _model(near)))
	_shoot([6, 6, 6, 6, 6])
	var target: ModelState = _model(b)
	assert_true(target.out_of_action)
	assert_not_null(state.get_model(b), "still in the game state")
	assert_false(state.rules.sight.can_see(state, _model(a), target))
	assert_string_contains(Attacks.shot_error(state, _model(a), 0, b), "Out of Action")
	assert_false(MeleeZone.in_melee(state, _model(near)), "not in melee")
	assert_false(TurnFlow.has_unactivated(state, 1), "takes no activation")
	assert_eq(TurnFlow.count_standing(state, 1), 0)


func test_out_of_action_is_restored_by_undo() -> void:
	var size: int = state.history.size()
	_shoot([6, 6, 6, 6, 6])
	assert_true(_model(b).out_of_action)
	assert_true(state.undo_to(size))
	assert_false(_model(b).out_of_action)
	assert_true(state.rules.sight.can_see(state, _model(a), _model(b)))
