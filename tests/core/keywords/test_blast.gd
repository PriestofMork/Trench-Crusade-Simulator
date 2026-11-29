extends GutTest
## BLAST, SCATTER, FUMBLE and USES PER GAME (brief 014).

const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"test_launcher", {"name": "Test Launcher", "tags": ["RANGED(24)", "2-HANDED", "BLAST(3)"]}),
		AttackHelper.weapon(&"test_mortar", {"name": "Test Mortar", "tags": ["RANGED(24)", "2-HANDED", "BLAST(1)", "SCATTER"]}),
		AttackHelper.weapon(&"test_bomb", {"name": "Test Bomb", "tags": ["GRENADE", "RANGED(12)", "BLAST(2)"]}),
		AttackHelper.weapon(&"test_dud", {"name": "Test Dud", "tags": ["GRENADE", "RANGED(12)", "BLAST(2)", "FUMBLE"]}),
		AttackHelper.weapon(&"test_jammer", {"name": "Test Jammer", "tags": ["RANGED(12)", "1-HANDED", "FUMBLE"]}),
		AttackHelper.weapon(&"test_satchel", {"name": "Test Satchel", "tags": ["GRENADE", "RANGED(12)", "USES PER GAME(1)", "BLAST(2)"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"test_launcher"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(20, 0, 10))


func _arm(weapon: StringName) -> void:
	state.get_model(a).weapons = [weapon] as Array[StringName]
	TurnHelper.ready_to_act(state, a)


func _shoot(faces: Array[int], target: int = -1) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b if target == -1 else target))
	assert_eq(result.error, "")
	result.events.append_array(AttackHelper.spend_nothing(state))
	return result


func _hit_ids(events: Array[GameEvent]) -> Array[int]:
	var ids: Array[int] = []
	for event: GameEvent in AttackHelper.of_kind(events, E.BLAST_HITS):
		ids.assign(event.data["hit_ids"])
	return ids


func _injured(events: Array[GameEvent]) -> Array[int]:
	var ids: Array[int] = []
	for result: RollResult in AttackHelper.rolls_of(events, RollRequest.Kind.INJURY):
		ids.append(result.request.target_id)
	return ids


func test_a_blast_hits_what_the_point_sees_within_x_and_friends_near_hit_enemies() -> void:
	var near: int = AttackHelper.place(state, 1, Vector3(22, 0, 10))  # 1.37" from the point
	var outside: int = AttackHelper.place(state, 1, Vector3(20, 0, 6.2))  # 3.17"
	var hidden: int = AttackHelper.place(state, 1, Vector3(20, 0, 12.6))  # 1.97", behind a wall
	AttackHelper.piece(state, Vector2(20, 11.5), Vector3(3, 3, 0.3))
	var friend: int = AttackHelper.place(state, 0, Vector3(23.8, 0, 9))  # 3.30" out, but 0.80" from `near`
	_arm(&"test_launcher")
	var result: CommandResult = _shoot([4, 4, 1, 1, 1, 1, 1, 1])
	assert_eq(_hit_ids(result.events), [b, near, friend] as Array[int], "the target, then by distance; not outside, not hidden")
	assert_false(_hit_ids(result.events).has(outside))
	assert_false(_hit_ids(result.events).has(hidden))
	assert_eq(_injured(result.events), [b, near, friend] as Array[int], "one injury roll each, in that order")
	assert_null(state.resolution)


func test_only_the_chosen_target_gets_the_critical_die() -> void:
	AttackHelper.place(state, 1, Vector3(21.5, 0, 10))
	_arm(&"test_launcher")
	var result: CommandResult = _shoot([6, 6, 1, 1, 1, 1])
	var injuries: Array[RollResult] = AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)
	assert_eq(injuries.size(), 2)
	assert_true(injuries[0].request.context[Attacks.CRITICAL], "the chosen target")
	assert_false(injuries[1].request.context[Attacks.CRITICAL], "the other model hit")


func test_no_into_melee_d6_for_a_blast() -> void:
	AttackHelper.place(state, 0, Vector3(20, 0, 11.4))  # in melee with b
	_arm(&"test_launcher")
	var result: CommandResult = _shoot([4, 4, 1, 1, 1, 1])
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.D6).size(), 0)
	assert_eq(AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE).size(), 0)
	assert_eq(_hit_ids(result.events).size(), 2, "the enemy and the friend in its melee")


func test_a_blast_on_a_model_in_melee_hits_the_whole_melee_once_each() -> void:
	# b's melee: a friend of the shooter, and another enemy in melee with that friend.
	var friend: int = AttackHelper.place(state, 0, Vector3(20, 0, 11.4))
	var far_enemy: int = AttackHelper.place(state, 1, Vector3(20, 0, 13.2))  # 2.6" from the point, 0.5" from the friend
	var bystander: int = AttackHelper.place(state, 1, Vector3(20, 0, 20))
	state.get_model(a).weapons = [&"test_mortar"] as Array[StringName]
	TurnHelper.ready_to_act(state, a)
	var result: CommandResult = _shoot([4, 4, 1, 1, 1, 1, 1, 1])
	var ids: Array[int] = _hit_ids(result.events)
	assert_eq(ids.size(), 3, "b, the friend and the far enemy, each once")
	assert_true(ids.has(far_enemy), "in the melee, outside BLAST(1)")
	assert_false(ids.has(bystander))
	assert_eq(ids[0], b, "the target first")
	assert_true(ids.has(friend))


func test_a_ground_point_needs_sight_and_range_and_gets_no_cover() -> void:
	_arm(&"test_launcher")
	AttackHelper.piece(state, Vector2(14, 20), Vector3(4, 3, 0.3))
	assert_string_contains(ShootPointCommand.new(0, a, Vector3(10, 0, 36)).validate(state), "out of range")
	assert_string_contains(ShootPointCommand.new(0, a, Vector3(14, 0, 22)).validate(state), "cannot see")
	state.dice = AttackHelper.LoadedDice.new([4, 4])
	var result: CommandResult = state.submit(ShootPointCommand.new(0, a, Vector3(10, 0, 25)))
	assert_eq(result.error, "")
	var roll: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0]
	assert_not_null(AttackHelper.modifier(roll.modifiers, &"long_range"), "long range by the distance to the point (14.4\" of 24\")")
	assert_null(AttackHelper.modifier(roll.modifiers, &"cover"))
	assert_eq(_hit_ids(result.events), [] as Array[int], "nobody near the point")


func test_a_grenade_cannot_target_the_ground() -> void:
	_arm(&"test_bomb")
	assert_string_contains(ShootPointCommand.new(0, a, Vector3(14, 0, 10)).validate(state), "grenade")


func test_scatter_moves_a_missed_point_exactly_7_minus_the_total() -> void:
	var other: int = AttackHelper.place(state, 1, Vector3(20, 0, 14.5))
	_arm(&"test_mortar")
	var result: CommandResult = _shoot([1, 3])
	assert_eq(state.pending.kind, PendingDecision.Kind.SCATTER)
	assert_eq(state.pending.player, 1, "the opponent decides")
	assert_eq(state.pending.budget, 3.0, "7 - 4")
	assert_ne(ScatterCommand.new(0, Vector3(20, 0, 13)).validate(state), "", "not the attacker's decision")
	assert_string_contains(ScatterCommand.new(1, Vector3(20, 0, 12)).validate(state), "exactly", "2\" is not 3\"")
	var scattered: CommandResult = state.submit(ScatterCommand.new(1, Vector3(20, 0, 13)))
	assert_eq(scattered.error, "")
	scattered.events.append_array(AttackHelper.spend_nothing(state))
	assert_eq(AttackHelper.rolls_of(scattered.events, RollRequest.Kind.SUCCESS).size(), 0, "no further attack roll")
	assert_eq(_hit_ids(scattered.events), [other] as Array[int], "0.87\" from the new point; b is 2.37\" from it, out of BLAST(1)")
	for injury: RollResult in AttackHelper.rolls_of(scattered.events, RollRequest.Kind.INJURY):
		assert_false(injury.request.context[Attacks.CRITICAL])
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_MISSED).size(), 0)


func test_the_new_point_needs_sight_to_the_old_one_and_the_table() -> void:
	AttackHelper.piece(state, Vector2(20, 12), Vector3(4, 3, 0.3))
	_arm(&"test_mortar")
	_shoot([1, 3])
	assert_string_contains(ScatterCommand.new(1, Vector3(20, 0, 13)).validate(state), "line of sight", "behind the wall")
	before_each()
	_arm(&"test_mortar")
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(state.execute(ShootPointCommand.new(0, a, Vector3(10, 0, 4))), "")
	assert_eq(state.pending.budget, 5.0)
	assert_string_contains(ScatterCommand.new(1, Vector3(10, 0, -1)).validate(state), "off the table")
	assert_eq(state.execute(ScatterCommand.new(1, Vector3(15, 0, 4))), "")
	before_each()
	_arm(&"test_mortar")
	_shoot([4, 4, 1, 1])
	assert_null(state.pending, "a hit does not scatter")


func test_a_scatter_with_no_possible_spot_misses() -> void:
	state.get_model(a).position = Vector3(26, 0, 16)
	for wall: Array in [[Vector2(26, 14.5), Vector3(3.3, 3, 0.3)], [Vector2(26, 17.5), Vector3(3.3, 3, 0.3)],
			[Vector2(24.5, 16), Vector3(0.3, 3, 3.3)], [Vector2(27.5, 16), Vector3(0.3, 3, 3.3)]]:
		AttackHelper.piece(state, wall[0], wall[1])
	_arm(&"test_mortar")
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var result: CommandResult = state.submit(ShootPointCommand.new(0, a, Vector3(26.8, 0, 16)))
	assert_eq(result.error, "")
	assert_null(state.pending, "walled in: no spot 5\" away sees the point")
	var missed: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACK_MISSED)
	assert_eq(missed.size(), 1)
	assert_string_contains(String(missed[0].data["reason"]), "cannot scatter")


func test_uses_per_game_refuses_a_second_use() -> void:
	_arm(&"test_satchel")
	_shoot([4, 4, 1, 1])
	assert_string_contains(Attacks.shot_error(state, state.get_model(a), 0, b), "used up")


func test_fumble_hits_the_attacker_only_on_items_that_list_it() -> void:
	_arm(&"test_dud")
	var fumbled: CommandResult = _shoot([1, 1, 1, 1, 1, 1])
	assert_eq(AttackHelper.of_kind(fumbled.events, E.FUMBLED).size(), 1)
	assert_eq(_hit_ids(fumbled.events), [a] as Array[int], "a blast at its feet")
	before_each()
	_arm(&"test_bomb")
	var missed: CommandResult = _shoot([1, 1])
	assert_eq(AttackHelper.of_kind(missed.events, E.FUMBLED).size(), 0, "no FUMBLE listed: a plain miss")
	assert_eq(_injured(missed.events), [] as Array[int])
	before_each()
	_arm(&"test_jammer")
	var jammed: CommandResult = _shoot([1, 1, 1, 1])
	assert_eq(_injured(jammed.events), [a] as Array[int], "without BLAST: one injury roll against the attacker")
