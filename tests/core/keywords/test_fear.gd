extends GutTest
## FEAR (ruling 4 of brief 010b): melee attacks against the model get -1 die
## ("Fear" in the breakdown), unless the attacker has FEAR itself or NEGATE
## FEAR. Ranged attacks do not.

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	b = AttackHelper.place_full(state, 1, Vector3(11.3, 0, 10), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"fear")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, a)


func _attack_roll(faces: Array[int] = [6, 5, 4, 1, 1]) -> RollResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"fight"))
	assert_eq(result.error, "")
	return AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0]


func test_melee_attacks_against_fear_get_minus_one_die() -> void:
	var roll: RollResult = _attack_roll()
	var fear: RollModifier = AttackHelper.modifier(roll.modifiers, &"fear")
	assert_not_null(fear)
	assert_eq(fear.dice, -1)
	assert_eq(fear.label, "Fear")
	assert_eq(roll.dice.size(), 3, "2d6 at -1")
	assert_eq(roll.total, 9, "the lowest two of 6, 5, 4")


func test_an_attacker_with_fear_ignores_it() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"fear")] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_attack_roll().modifiers, &"fear"))


func test_an_attacker_with_negate_fear_ignores_it() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"negate", [&"fear"] as Array[StringName])] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_attack_roll().modifiers, &"fear"))


func test_a_golem_attacker_has_negate_fear() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"golem")] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_attack_roll().modifiers, &"fear"))


func test_no_fear_without_the_keyword() -> void:
	state.get_model(b).keywords = [] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_attack_roll().modifiers, &"fear"))


func test_ranged_attacks_get_no_fear_penalty() -> void:
	var shooter: int = AttackHelper.place(state, 0, Vector3(10, 0, 20), [&"bolt_carbine"] as Array[StringName])
	var target: int = AttackHelper.place_full(state, 1, Vector3(16, 0, 20), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"fear")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, shooter)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, shooter, &"shoot", target))
	var roll: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(roll.modifiers, &"fear"))


func test_fear_on_the_attacker_does_nothing_to_its_target() -> void:
	state.get_model(b).keywords = [] as Array[KeywordEntry]
	state.get_model(a).keywords = [AttackHelper.keyword(&"fear")] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_attack_roll().modifiers, &"fear"))
