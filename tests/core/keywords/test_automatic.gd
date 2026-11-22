extends GutTest
## AUTOMATIC (X) (ruling 4 of brief 010): one Shoot makes X full attacks; the
## first against the declared target, each later one against the same target
## or an enemy within 6" of the target just attacked, the player choosing
## among the legal ones; none left loses the rest. Undo and redo work across
## the chain.

const E = GameEvent.Kind

var state: GameState
var a: int
var b: int
var c: int
var far: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"rivet_gun"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(20, 0, 10), [&"hook_blade"] as Array[StringName])
	c = AttackHelper.place(state, 1, Vector3(20, 0, 14), [&"hook_blade"] as Array[StringName])
	far = AttackHelper.place(state, 1, Vector3(20, 0, 26), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _shoot(faces: Array[int], target: int = -1) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, a, &"shoot", b if target == -1 else target))


func _targets(events: Array[GameEvent]) -> Array[int]:
	var found: Array[int] = []
	for event: GameEvent in AttackHelper.of_kind(events, E.ATTACK_STARTED):
		found.append(int(event.data["target_id"]))
	return found


func test_three_attacks_switching_targets() -> void:
	var first: CommandResult = _shoot([1, 1, 1, 1, 1, 1])
	assert_eq(first.error, "")
	assert_eq(_targets(first.events), [b] as Array[int], "the first against the declared target")
	assert_eq(state.pending.kind, PendingDecision.Kind.ATTACK_CHOICE)
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(0, c)] as Array[Vector2i], "b again, or c within 6\"; not the far one")
	var second: CommandResult = state.submit(ChooseAttackCommand.new(0, 0, c))
	assert_eq(second.error, "")
	assert_eq(_targets(second.events), [c] as Array[int])
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(0, c)] as Array[Vector2i], "an earlier target again")
	var third: CommandResult = state.submit(ChooseAttackCommand.new(0, 0, b))
	assert_eq(_targets(third.events), [b] as Array[int])
	assert_null(state.pending, "three attacks made")
	assert_null(state.resolution)
	assert_eq(AttackHelper.rolls_of(first.events, RollRequest.Kind.SUCCESS).size(), 1, "each attack its own roll")
	assert_eq(AttackHelper.of_kind(third.events, E.ATTACKS_FINISHED).size(), 1)


func test_the_chain_keeps_the_declared_weapon() -> void:
	state.get_model(a).weapons = [&"rivet_gun", &"choke_grenade"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b, false, Transitions.DescentMode.DROP, 0)), "", "the Rivet Gun declared")
	for step: int in 2:
		assert_eq(state.pending.kind, PendingDecision.Kind.ATTACK_CHOICE)
		for option: Vector2i in state.pending.attack_options:
			assert_eq(option.x, 0, "only the Rivet Gun, never the grenade")
		assert_ne(state.execute(ChooseAttackCommand.new(0, 1, b)), "", "the grenade is refused")
		assert_eq(state.execute(ChooseAttackCommand.new(0, 0, c)), "")
	assert_null(state.pending)


func test_each_attack_is_a_full_attack_with_no_off_hand() -> void:
	_shoot([1, 1])
	var second: CommandResult = state.submit(ChooseAttackCommand.new(0, 0, c))
	var roll: RollResult = AttackHelper.rolls_of(second.events, RollRequest.Kind.SUCCESS)[0]
	assert_eq(roll.request.target_id, c)
	assert_null(AttackHelper.modifier(roll.modifiers, &"off_hand"), "ranged attacks are never off-hand")


func test_only_one_legal_target_is_attacked_without_asking() -> void:
	state.get_model(c).position = Vector3(30, 0, 30)
	var result: CommandResult = _shoot([1, 1, 1, 1, 1, 1])
	assert_eq(_targets(result.events), [b, b, b] as Array[int])
	assert_null(state.pending)


func test_with_no_legal_target_left_the_rest_are_lost() -> void:
	state.get_model(c).position = Vector3(30, 0, 30)
	# A hit and an injury of 12 take b Out of Action; nobody is within 6" of it.
	var result: CommandResult = _shoot([6, 5, 6, 6])
	assert_true(state.get_model(b).out_of_action)
	var lost: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACKS_LOST)
	assert_eq(lost.size(), 1)
	assert_eq(int(lost[0].data["lost"]), 2)
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 1)
	assert_null(state.resolution)


func test_a_target_out_of_sight_or_range_is_not_offered() -> void:
	# c is within 6" of b but beyond the Rivet Gun's 18".
	state.get_model(c).position = Vector3(30, 0, 10)
	_shoot([1, 1, 1, 1, 1, 1])
	assert_null(state.pending, "only b is legal: no choice")


func test_undo_and_redo_across_the_chain() -> void:
	_shoot([1, 1, 1, 1, 1, 1])
	var options: Array[Vector2i] = state.pending.attack_options.duplicate()
	assert_eq(state.execute(ChooseAttackCommand.new(0, 0, c)), "")
	assert_true(state.undo())
	assert_eq(state.pending.kind, PendingDecision.Kind.ATTACK_CHOICE, "back at the choice")
	assert_eq(state.pending.attack_options, options)
	assert_eq((state.resolution as AttackResolution).slots_left.size(), 2)
	var redone: CommandResult = state.redo()
	assert_eq(redone.error, "")
	assert_eq(_targets(redone.events), [c] as Array[int])
	assert_true(state.undo())
	assert_true(state.undo())
	assert_null(state.resolution, "before the Shoot")
	assert_true(state.turn.shots.is_empty())


func test_the_shoot_records_its_weapon() -> void:
	_shoot([1, 1, 1, 1, 1, 1])
	assert_eq(state.turn.shots, [0] as Array[int])


func test_a_target_more_than_6_from_an_earlier_target_is_refused() -> void:
	# Ruling 6 of brief 013: all targets of one Shoot within 6" of each other.
	# d is within 6" of c, but more than 6" from b, the first target.
	var d: int = AttackHelper.place(state, 1, Vector3(20, 0, 19.5), [&"hook_blade"] as Array[StringName])
	_shoot([1, 1, 1, 1, 1, 1])
	assert_eq(state.execute(ChooseAttackCommand.new(0, 0, c)), "")
	assert_false(state.pending.attack_options.has(Vector2i(0, d)), "d is too far from b")
	assert_ne(state.execute(ChooseAttackCommand.new(0, 0, d)), "", "refused")
