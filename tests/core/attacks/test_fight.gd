extends GutTest
## The Fight action (rulings 8 and 9 of brief 009): only in melee; one attack
## per melee weapon, the player choosing the weapon and target of each in
## turn when there is a choice (ATTACK_CHOICE); every attack after the first
## is off-hand (-1 die); the Melee characteristic, the weapon and a defended
## obstacle modify it.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"hook_blade", &"hook_blade"] as Array[StringName], 32, 0, 1)
	b = AttackHelper.place(state, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"trench_maul"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _fight(model: int = -1) -> CommandResult:
	var id: int = a if model == -1 else model
	return state.submit(BeginActionCommand.new(state.get_model(id).player, id, &"fight"))


func _attack_rolls(events: Array[GameEvent]) -> Array[RollResult]:
	var found: Array[RollResult] = []
	for result: RollResult in AttackHelper.results(events):
		if result.request.kind == RollRequest.Kind.SUCCESS:
			found.append(result)
	return found


func test_only_in_melee() -> void:
	state.get_model(b).position = Vector3(20, 0, 10)
	assert_string_contains(_fight().error, "only for a model in melee")


func test_one_attack_per_melee_weapon_the_second_off_hand() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1])
	var result: CommandResult = _fight()
	assert_eq(result.error, "")
	var started: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACK_STARTED)
	assert_eq(started.size(), 2, "two Hook Blades: two attacks")
	assert_eq([started[0].data["slot"], started[1].data["slot"]], [0, 1])
	assert_false(started[0].data["off_hand"])
	assert_true(started[1].data["off_hand"])
	var rolls: Array[RollResult] = _attack_rolls(result.events)
	assert_eq(AttackHelper.sources(rolls[0].modifiers), [&"melee_characteristic"] as Array[StringName], "the main-hand attack")
	assert_eq(AttackHelper.sources(rolls[1].modifiers), [&"melee_characteristic", &"off_hand"] as Array[StringName])
	assert_eq(rolls[1].dice.size(), 2, "+1 Melee and -1 off-hand cancel")
	assert_null(state.resolution)
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACKS_FINISHED).size(), 1)


func test_a_two_handed_weapon_makes_one_attack() -> void:
	TurnHelper.ready_to_act(state, b)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 1, 1])
	var result: CommandResult = _fight(b)
	assert_eq(result.error, "")
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 1)
	var injury: RollResult = AttackHelper.results(result.events)[1]
	assert_true(AttackHelper.sources(injury.modifiers).has(&"injury_dice"), "the maul's +1 INJURY DICE")


func test_the_player_chooses_targets_among_several_enemies() -> void:
	var c: int = AttackHelper.place(state, 1, Vector3(10, 0, 10 + 2 * R32 + 0.5), [&"hook_blade"] as Array[StringName])
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	var result: CommandResult = _fight()
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 0, "nothing before the choice")
	var pending: PendingDecision = state.pending
	assert_eq(pending.kind, PendingDecision.Kind.ATTACK_CHOICE)
	assert_eq(pending.player, 0)
	assert_eq(pending.attack_options, [Vector2i(0, b), Vector2i(0, c)] as Array[Vector2i], "the same blade twice is one choice")
	assert_ne(state.execute(ChooseAttackCommand.new(1, 0, c)), "", "not the other player's choice")
	assert_ne(state.execute(ChooseAttackCommand.new(0, 1, c)), "", "not on offer")
	var first: Array[GameEvent] = state.submit(ChooseAttackCommand.new(0, 0, c)).events
	assert_eq(AttackHelper.of_kind(first, E.ATTACK_STARTED)[0].data["target_id"], c)
	assert_eq(state.pending.kind, PendingDecision.Kind.ATTACK_CHOICE, "and the off-hand attack")
	assert_eq(state.pending.attack_options, [Vector2i(1, b), Vector2i(1, c)] as Array[Vector2i])
	var second: Array[GameEvent] = state.submit(ChooseAttackCommand.new(0, 1, b)).events
	var started: GameEvent = AttackHelper.of_kind(second, E.ATTACK_STARTED)[0]
	assert_eq(started.data["target_id"], b)
	assert_true(started.data["off_hand"])
	assert_null(state.resolution)


func test_the_player_chooses_the_order_of_different_weapons() -> void:
	state.rules.items = AttackHelper.catalog_with([AttackHelper.melee_weapon(&"test_knife", 1, 1)] as Array[Weapon])
	state.get_model(a).weapons = [&"hook_blade", &"test_knife"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1])
	_fight()
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(1, b)] as Array[Vector2i])
	var events: Array[GameEvent] = state.submit(ChooseAttackCommand.new(0, 1, b)).events
	var started: Array[GameEvent] = AttackHelper.of_kind(events, E.ATTACK_STARTED)
	assert_eq(started.size(), 2, "the second follows by itself: one choice left")
	assert_eq(started[0].data["weapon_id"], &"test_knife", "main hand")
	assert_eq(started[1].data["weapon_id"], &"hook_blade", "off hand")


func test_the_fight_ends_when_no_enemy_is_left() -> void:
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6, 6])
	var result: CommandResult = _fight()
	assert_true(state.get_model(b).out_of_action, "a critical hit and 13 on the injury roll")
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 1, "no one left for the second blade")
	assert_null(state.resolution)


func test_defended_obstacle() -> void:
	# 0.9" apart with a 1" sandbag between them.
	state.get_model(b).position = Vector3(10 + 2 * R32 + 0.9, 0, 10)
	AttackHelper.piece(state, Vector2(10 + R32 + 0.45, 10), Vector3(0.3, 1.0, 3))
	var request: RollRequest = Attacks.attack_request(state, state.get_model(a), state.get_model(b), 0, Attacks.MELEE)
	assert_true(AttackHelper.sources(RollPipeline.modifiers_for(state, request)).has(&"defended_obstacle"))
	var other: RollRequest = Attacks.attack_request(state, state.get_model(a), state.get_model(b), 0, Attacks.RANGED)
	assert_false(AttackHelper.sources(RollPipeline.modifiers_for(state, other)).has(&"defended_obstacle"), "melee only")


func test_no_defended_obstacle_when_the_piece_is_not_between() -> void:
	state.get_model(b).position = Vector3(10 + 2 * R32 + 0.9, 0, 10)
	AttackHelper.piece(state, Vector2(10 + 2 * R32 + 0.9 + R32 + 0.3, 10), Vector3(0.3, 1.0, 3))
	var request: RollRequest = Attacks.attack_request(state, state.get_model(a), state.get_model(b), 0, Attacks.MELEE)
	assert_false(AttackHelper.sources(RollPipeline.modifiers_for(state, request)).has(&"defended_obstacle"))


func test_a_model_without_a_melee_weapon_cannot_fight() -> void:
	state.get_model(a).weapons = [&"snub_pistol"] as Array[StringName]
	assert_string_contains(_fight().error, "no melee weapon")
