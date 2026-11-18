extends GutTest
## Shooting into melee (ruling 7 of brief 009): a d6 through the dice
## service; 1-3 the attack goes against one of the attacker's own models in
## that melee (picked at random through the dice service if several), 4-6
## against the chosen enemy; a new target that is not a legal target misses;
## modifiers are worked out against the actual target.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var shooter: int
var enemy: int
var friend: int


func before_each() -> void:
	state = GameState.new(1)
	shooter = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"snub_pistol"] as Array[StringName])
	enemy = AttackHelper.place(state, 1, Vector3(14, 0, 10))
	friend = AttackHelper.place(state, 0, Vector3(14, 0, 10 + 2 * R32 + 0.2))
	TurnHelper.ready_to_act(state, shooter)


func _shoot() -> CommandResult:
	var result: CommandResult = state.submit(BeginActionCommand.new(0, shooter, &"shoot", enemy))
	assert_eq(result.error, "")
	return result


func _attack_roll(events: Array[GameEvent]) -> RollResult:
	for result: RollResult in AttackHelper.results(events):
		if result.request.kind == RollRequest.Kind.SUCCESS:
			return result
	return null


func test_a_target_not_in_melee_needs_no_d6() -> void:
	state.get_model(friend).position = Vector3(14, 0, 20)
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var result: CommandResult = _shoot()
	assert_eq(AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE).size(), 0)
	assert_eq(AttackHelper.results(result.events).size(), 1, "only the attack roll")


func test_one_to_three_hits_the_friendly_model() -> void:
	state.dice = AttackHelper.LoadedDice.new([3, 6, 5, 1, 1])
	var result: CommandResult = _shoot()
	var rolls: Array[RollResult] = AttackHelper.results(result.events)
	assert_eq(rolls[0].request.kind, RollRequest.Kind.D6, "the d6 first, in the tray")
	assert_eq(rolls[0].total, 3)
	var into: GameEvent = AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE)[0]
	assert_true(into.data["own"])
	assert_eq(into.data["target_id"], friend)
	assert_eq(_attack_roll(result.events).request.target_id, friend, "the attack goes against the friend")
	assert_eq(rolls[2].request.target_id, friend, "and so does the injury")
	assert_eq(state.get_model(friend).marker_count(Markers.BLOOD), 1)
	assert_eq(state.get_model(enemy).marker_count(Markers.BLOOD), 0)


func test_four_to_six_hits_the_chosen_enemy() -> void:
	state.dice = AttackHelper.LoadedDice.new([4, 1, 1])
	var result: CommandResult = _shoot()
	var into: GameEvent = AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE)[0]
	assert_false(into.data["own"])
	assert_eq(_attack_roll(result.events).request.target_id, enemy)


func test_one_of_several_friends_is_picked_at_random_through_the_dice() -> void:
	var second: int = AttackHelper.place(state, 0, Vector3(14, 0, 10 - 2 * R32 - 0.2))
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1], [1] as Array[int])
	var result: CommandResult = _shoot()
	var into: GameEvent = AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE)[0]
	assert_eq(into.data["picked_from"], 2)
	assert_eq(into.data["target_id"], second, "pick 1 of [friend, second]")
	state.undo()
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1], [0] as Array[int])
	assert_eq(AttackHelper.of_kind(_shoot().events, E.SHOT_INTO_MELEE)[0].data["target_id"], friend)


func test_an_illegal_new_target_means_a_miss() -> void:
	# The friend stands beyond the pistol's 10" though the enemy is within it.
	state.get_model(enemy).position = Vector3(10 + 2 * R32 + 9.5, 0, 10)
	state.get_model(friend).position = Vector3(10 + 2 * R32 + 9.5 + 0.9, 0, 10 + 1.0)
	assert_true(MeleeZone.in_melee(state, state.get_model(enemy)))
	assert_false(Attacks.in_range(state.rules.weapons.get_weapon(&"snub_pistol"), state.get_model(shooter), state.get_model(friend)))
	state.dice = AttackHelper.LoadedDice.new([2])
	var result: CommandResult = _shoot()
	var missed: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACK_MISSED)
	assert_eq(missed.size(), 1)
	assert_string_contains(String(missed[0].data["reason"]), "out of range")
	assert_null(_attack_roll(result.events), "no attack roll")
	assert_null(state.resolution)


func test_modifiers_are_worked_out_against_the_actual_target() -> void:
	# The friend (not the enemy) is behind a sandbag.
	AttackHelper.piece(state, Vector2(14 - R32 - 0.35, 10 + 2 * R32 + 0.2), Vector3(0.5, 1.0, 1.2))
	assert_false(Cover.in_cover(state, state.get_model(shooter), state.get_model(enemy)))
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var to_friend: RollResult = _attack_roll(_shoot().events)
	assert_true(AttackHelper.sources(to_friend.modifiers).has(&"cover"))
	state.undo()
	state.dice = AttackHelper.LoadedDice.new([5, 1, 1])
	var to_enemy: RollResult = _attack_roll(_shoot().events)
	assert_false(AttackHelper.sources(to_enemy.modifiers).has(&"cover"))
