extends GutTest
## TOUGH (ruling 7 of brief 010b): the model's first Out of Action result of
## the game, of any kind (a Bloodbath included), counts as a Down result
## instead, applied in full (ruling 8). That it was used is recorded; undo
## restores it.

const E = GameEvent.Kind
## A gun with no dice of its own, so a shot rolls exactly two attack dice.
static var PLAIN_GUN: Callable = func() -> Weapon:
	return AttackHelper.weapon(&"plain_gun", {"name": "Plain Gun", "category": "ranged", "hands": 2, "range": 24})

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([PLAIN_GUN.call()] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"plain_gun"] as Array[StringName])
	b = AttackHelper.place_full(state, 1, Vector3(14, 0, 10), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"tough")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, a)


func _shoot(faces: Array[int]) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, a, &"shoot", b))


func _second_shot(faces: Array[int]) -> CommandResult:
	var other: int = AttackHelper.place(state, 0, Vector3(14, 0, 5), [&"plain_gun"] as Array[StringName])
	TurnHelper.ready_to_act(state, other)
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, other, &"shoot", b))
	# The injury roll asks about the blood marker the first Down placed.
	result.events.append_array(AttackHelper.spend_nothing(state))
	return result


func test_the_first_out_of_action_becomes_down() -> void:
	var result: CommandResult = _shoot([6, 5, 6, 6])
	var tough: ModelState = state.get_model(b)
	assert_true(tough.on_table())
	assert_true(tough.down)
	assert_eq(tough.marker_count(Markers.BLOOD), 1)
	assert_eq(tough.spent_keywords, [&"tough"] as Array[StringName])
	var applied: GameEvent = AttackHelper.of_kind(result.events, E.INJURY_APPLIED)[0]
	assert_eq(String(applied.data["converted"]), "Tough: Out of Action becomes Down")
	assert_string_contains(String(applied.data["text"]), "Tough: Out of Action becomes Down")


func test_only_once_a_game() -> void:
	_shoot([6, 5, 6, 6])
	_second_shot([6, 5, 6, 6])
	assert_false(state.get_model(b).on_table(), "the second Out of Action counts")


func test_a_result_that_is_not_out_of_action_does_not_use_it() -> void:
	_shoot([6, 5, 4, 3])
	assert_true(state.get_model(b).down)
	assert_eq(state.get_model(b).spent_keywords, [] as Array[StringName])


func test_a_bloodbath_is_converted_too() -> void:
	state.get_model(b).set_markers(Markers.BLOOD, 6)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	state.submit(RollChoiceCommand.new(0, 0, [6, 1] as Array[int]))
	assert_true(state.get_model(b).on_table())
	assert_true(state.get_model(b).down)
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 1, "6 spent on the Bloodbath, then the Down band's one")


func test_undo_restores_it() -> void:
	_shoot([6, 5, 6, 6])
	assert_true(state.undo())
	var tough: ModelState = state.get_model(b)
	assert_eq(tough.spent_keywords, [] as Array[StringName])
	assert_false(tough.down)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 6, 6])
	var again: CommandResult = state.redo()
	assert_eq(again.error, "")
	assert_eq(tough.spent_keywords, [&"tough"] as Array[StringName], "the same dice again")
	assert_true(tough.down)


func test_replay_from_the_seed_and_the_command_log_gives_the_same() -> void:
	# Seeded dice (undo restores their position): two hits, both 9+ to injure.
	var seed_value: int = DiceRig.seed_for_sequence([[2, 2, true, 7, 11], [2, 2, true, 9, 12], [2, 2, true, 7, 11], [2, 2, true, 9, 12]])
	assert_ne(seed_value, -1)
	state.dice = Dice.new(seed_value)
	var other: int = AttackHelper.place(state, 0, Vector3(14, 0, 5), [&"plain_gun"] as Array[StringName])
	var start: int = state.history.size()
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	assert_eq(state.get_model(b).spent_keywords, [&"tough"] as Array[StringName])
	TurnHelper.ready_to_act(state, other)
	assert_eq(state.execute(BeginActionCommand.new(0, other, &"shoot", b)), "")
	AttackHelper.spend_nothing(state)
	assert_false(state.get_model(b).on_table())
	var steps: int = state.history.size() - start
	assert_true(state.undo_to(start))
	assert_eq(state.get_model(b).spent_keywords, [] as Array[StringName], "undone")
	assert_true(state.get_model(b).on_table())
	for i: int in steps:
		assert_eq(state.redo().error, "")
	assert_false(state.get_model(b).on_table(), "the same dice, the same results")
	assert_eq(state.get_model(b).spent_keywords, [&"tough"] as Array[StringName])


func test_a_fall_out_of_action_counts_too() -> void:
	# Any kind of Out of Action: the injury roll of a fall works the same way.
	var tough: ModelState = state.get_model(b)
	var request: RollRequest = Falling.injury_request(tough, 6.0, "a fall")
	var reaction: RollReaction = state.rules.reaction(&"injury_result")
	var result: RollResult = RollResult.new()
	result.request = request
	result.total = 12
	var events: Array[GameEvent] = []
	reaction.react(state, result, events)
	assert_true(tough.on_table())
	assert_true(tough.down)
	assert_eq(tough.spent_keywords, [&"tough"] as Array[StringName])
