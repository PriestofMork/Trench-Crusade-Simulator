extends GutTest
## Free attacks on Retreat are real melee attacks (ruling 14 of brief 009):
## each enemy in melee attacks once with one melee weapon of its player's
## choice, with the normal modifiers; a Down result ends the retreat.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName], 32, 0, 1)
	TurnHelper.ready_to_act(state, a)


func _retreat(faces: Array[int]) -> Array[GameEvent]:
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"retreat"))
	assert_eq(result.error, "")
	return result.events


func test_a_free_attack_is_a_real_melee_attack() -> void:
	var events: Array[GameEvent] = _retreat([1, 1, 1])
	var started: Array[GameEvent] = AttackHelper.of_kind(events, E.ATTACK_STARTED)
	assert_eq(started.size(), 1)
	assert_eq(started[0].model_id, b)
	assert_true(started[0].data["free"])
	var roll: RollResult = AttackHelper.results(events)[0]
	assert_eq(roll.request.actor_id, b)
	assert_eq(roll.request.roller, 1, "the attacker's player rolls")
	assert_eq(AttackHelper.sources(roll.modifiers), [&"melee_characteristic"] as Array[StringName], "the normal modifiers")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "missed: the retreat goes on")
	assert_null(state.resolution)


func test_a_hit_rolls_injury_and_blood_stays() -> void:
	_retreat([6, 5, 1, 1, 2])
	assert_eq(state.get_model(a).marker_count(Markers.BLOOD), 1)
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)


func test_a_down_result_ends_the_retreat() -> void:
	var events: Array[GameEvent] = _retreat([6, 5, 1, 4, 3])
	assert_true(state.get_model(a).down)
	assert_eq(AttackHelper.of_kind(events, E.ACTIVATION_ENDED).size(), 1)
	assert_null(state.pending, "no move")
	assert_eq(state.turn.active_model_id, -1)
	assert_null(state.resolution)


func test_the_attackers_player_chooses_among_different_weapons() -> void:
	state.rules.weapons = AttackHelper.catalog_with([AttackHelper.melee_weapon(&"test_knife")] as Array[Weapon])
	state.get_model(b).weapons = [&"hook_blade", &"test_knife"] as Array[StringName]
	_retreat([1, 1, 1])
	var pending: PendingDecision = state.pending
	assert_eq(pending.kind, PendingDecision.Kind.ATTACK_CHOICE)
	assert_eq(pending.player, 1)
	assert_eq(pending.attack_options, [Vector2i(0, a), Vector2i(1, a)] as Array[Vector2i])
	var events: Array[GameEvent] = state.submit(ChooseAttackCommand.new(1, 1, a)).events
	var started: Array[GameEvent] = AttackHelper.of_kind(events, E.ATTACK_STARTED)
	assert_eq(started.size(), 1, "one attack, not one per weapon")
	assert_eq(started[0].data["weapon_id"], &"test_knife")
	assert_false(started[0].data["off_hand"])
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)


func test_two_of_the_same_weapon_need_no_choice() -> void:
	state.get_model(b).weapons = [&"hook_blade", &"hook_blade"] as Array[StringName]
	var events: Array[GameEvent] = _retreat([1, 1, 1])
	assert_eq(AttackHelper.of_kind(events, E.ATTACK_STARTED).size(), 1)


func test_an_attacker_without_a_melee_weapon_makes_none() -> void:
	state.get_model(b).weapons = [&"snub_pistol"] as Array[StringName]
	var events: Array[GameEvent] = _retreat([])
	assert_true(AttackHelper.of_kind(events, E.FREE_ATTACK)[0].data["no_weapon"])
	assert_eq(AttackHelper.of_kind(events, E.ATTACK_STARTED).size(), 0)
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)


func test_several_attackers_each_attack_in_the_chosen_order() -> void:
	var c: int = AttackHelper.place(state, 1, Vector3(10, 0, 10 + 2 * R32 + 0.5), [&"trench_maul"] as Array[StringName])
	_retreat([1, 1, 1, 1, 1])
	assert_eq(state.pending.kind, PendingDecision.Kind.FREE_ATTACK_ORDER)
	var events: Array[GameEvent] = state.submit(ChooseAttackOrderCommand.new(1, [c, b] as Array[int])).events
	var started: Array[GameEvent] = AttackHelper.of_kind(events, E.ATTACK_STARTED)
	assert_eq([started[0].model_id, started[1].model_id], [c, b])
	assert_eq(started[0].data["weapon_id"], &"trench_maul")


func test_undo_through_a_free_attack_restores_the_retreat() -> void:
	# The attacker's blessing marker: a prompt on its attack roll, inside the retreat.
	state.get_model(b).set_markers(Markers.BLESSING, 1)
	var size: int = state.history.size()
	state.dice = Dice.new(4)
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"retreat")), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_CHOICE)
	assert_true(state.resolution is AttackResolution, "the free attack under way")
	assert_true((state.resolution as AttackResolution).parent is RetreatResolution, "inside the retreat")
	var first: Array[RollResult] = AttackHelper.results(AttackHelper.spend_nothing(state))
	var blood: int = state.get_model(a).marker_count(Markers.BLOOD)
	var down: bool = state.get_model(a).down
	assert_true(state.undo_to(size + 1))
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_CHOICE)
	assert_true((state.resolution as AttackResolution).parent is RetreatResolution)
	var again: Array[RollResult] = AttackHelper.results(AttackHelper.spend_nothing(state))
	assert_eq(again.size(), first.size())
	assert_eq(again[0].dice, first[0].dice, "the same dice")
	assert_eq(state.get_model(a).marker_count(Markers.BLOOD), blood)
	assert_eq(state.get_model(a).down, down)
