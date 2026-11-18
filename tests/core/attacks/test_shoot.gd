extends GutTest
## The Shoot action (rulings 3 and 4 of brief 009): a ranged weapon, an enemy
## on the table, visible and in range edge to edge in 3D; not in melee; once
## per activation; not with Charge or Fight in the same activation.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10))
	b = AttackHelper.place(state, 1, Vector3(20, 0, 10))
	TurnHelper.ready_to_act(state, a)


func _shoot(target: int, slot: int = -1) -> CommandResult:
	return state.submit(BeginActionCommand.new(0, a, &"shoot", target, false, Transitions.DescentMode.DROP, slot))


func _ok(command: Command) -> Array[GameEvent]:
	var result: CommandResult = state.submit(command)
	assert_eq(result.error, "", command.get_script().get_global_name())
	return result.events


func test_a_shot_rolls_to_hit_then_to_injure() -> void:
	state.dice = AttackHelper.LoadedDice.new([6, 5, 1, 3, 2])
	var result: CommandResult = _shoot(b)
	assert_eq(result.error, "")
	var started: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACK_STARTED)
	assert_eq(started.size(), 1, "one attack")
	assert_eq(started[0].data["target_id"], b)
	assert_eq(started[0].data["weapon_id"], &"bolt_carbine", "its only ranged weapon")
	var rolls: Array[RollResult] = AttackHelper.results(result.events)
	assert_eq(rolls.size(), 2, "the attack roll and the injury roll")
	assert_eq(rolls[0].request.kind, RollRequest.Kind.SUCCESS)
	assert_true(rolls[0].request.allows_critical)
	assert_eq(rolls[0].dice, [6, 5, 1] as Array[int], "the carbine's +1 die")
	assert_eq(rolls[1].request.kind, RollRequest.Kind.INJURY)
	assert_eq(rolls[1].request.target_id, b)
	assert_eq(rolls[1].total, 5)
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 1, "2-6: one blood marker")
	assert_null(state.resolution)
	assert_eq(state.turn.active_model_id, a, "the activation goes on")


func test_a_miss_makes_no_injury_roll() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 2, 1])
	var result: CommandResult = _shoot(b)
	assert_eq(AttackHelper.results(result.events).size(), 1)
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_MISSED).size(), 1)
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 0)


func test_range_is_edge_to_edge() -> void:
	# The carbine reaches 22": exactly 22" edge to edge is in range.
	state.get_model(b).position = Vector3(10 + 2 * R32 + 22.0, 0, 10)
	assert_almost_eq(Attacks.distance(state.get_model(a), state.get_model(b)), 22.0, 0.0001)
	assert_eq(Attacks.shot_error(state, state.get_model(a), -1, b), "")
	state.get_model(b).position = Vector3(10 + 2 * R32 + 22.1, 0, 10)
	assert_string_contains(_shoot(b).error, "out of range")


func test_range_is_measured_in_3d() -> void:
	AttackHelper.piece(state, Vector2(5, 30), Vector3(3, 4, 3))
	var high: int = AttackHelper.place(state, 0, Vector3(5, 4, 30))
	# 21.9" apart seen from above, but 4" higher: more than 22" in 3D.
	var low: int = AttackHelper.place(state, 1, Vector3(5 + 2 * R32 + 21.9, 0, 30))
	var shooter: ModelState = state.get_model(high)
	var target: ModelState = state.get_model(low)
	assert_gt(Attacks.distance(shooter, target), 22.0)
	assert_string_contains(Attacks.shot_error(state, shooter, -1, low), "out of range")


func test_a_target_out_of_sight_is_refused() -> void:
	AttackHelper.piece(state, Vector2(15, 10), Vector3(0.5, 4, 6))
	assert_string_contains(_shoot(b).error, "cannot see")


func test_only_enemies_on_the_table() -> void:
	var friend: int = AttackHelper.place(state, 0, Vector3(10, 0, 20))
	assert_string_contains(_shoot(friend).error, "not an enemy")
	state.get_model(b).out_of_action = true
	assert_string_contains(_shoot(b).error, "Out of Action")


func test_a_down_target_can_be_shot() -> void:
	state.get_model(b).down = true
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	assert_eq(_shoot(b).error, "")


func test_a_model_in_melee_cannot_shoot() -> void:
	AttackHelper.place(state, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10))
	assert_string_contains(_shoot(b).error, "In melee")


func test_a_model_without_a_ranged_weapon_cannot_shoot() -> void:
	var unarmed: int = AttackHelper.place(state, 0, Vector3(10, 0, 30), [&"hook_blade"] as Array[StringName])
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(unarmed), &"shoot"), "no ranged weapon")


func test_with_two_ranged_weapons_the_weapon_must_be_chosen() -> void:
	var two: int = AttackHelper.place(state, 0, Vector3(14, 0, 10), [&"snub_pistol", &"snub_pistol"] as Array[StringName])
	var model: ModelState = state.get_model(two)
	assert_string_contains(Attacks.shot_error(state, model, -1, b), "Choose which ranged weapon")
	assert_eq(Attacks.shot_error(state, model, 1, b), "")
	assert_string_contains(Attacks.shot_error(state, state.get_model(a), 1, b), "not a ranged weapon", "slot 1 is the Hook Blade")


func test_one_shoot_per_activation() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	assert_eq(_shoot(b).error, "")
	assert_string_contains(_shoot(b).error, "already been used")


func test_shoot_then_charge_is_refused() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	assert_eq(_shoot(b).error, "")
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"charge"), "not allowed after Shoot")
	assert_string_contains(state.execute(BeginActionCommand.new(0, a, &"charge", b)), "not allowed after Shoot")


func test_charge_then_shoot_is_refused() -> void:
	# 9" away: a 1 on the D6 falls short, so the model is not in melee.
	state.get_model(b).position = Vector3(10 + 2 * R32 + 9.0, 0, 10)
	state.dice = AttackHelper.LoadedDice.new([1])
	_ok(BeginActionCommand.new(0, a, &"charge", b))
	assert_false(MeleeZone.in_melee(state, state.get_model(a)), "not in melee, so only the charge stops the shot")
	assert_eq(state.turn.active_model_id, a)
	assert_string_contains(_shoot(b).error, "not allowed after Charge")


func test_move_then_shoot_is_allowed() -> void:
	_ok(BeginActionCommand.new(0, a, &"move"))
	_ok(MoveCommand.new(0, a, [Vector3(11, 0, 10)] as Array[Vector3]))
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	assert_eq(_shoot(b).error, "")
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"dash"), "", "Dash is unaffected too")


func test_fight_then_shoot_is_refused_both_ways() -> void:
	var shoot: ActionDef = state.rules.action(&"shoot")
	assert_true(shoot.excludes.has(&"charge"))
	assert_true(shoot.excludes.has(&"fight"))
	var enemy: int = AttackHelper.place(state, 1, Vector3(10, 0, 10 + 2 * R32 + 0.5))
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	_ok(BeginActionCommand.new(0, a, &"fight"))
	assert_eq(state.resolution, null)
	# Out of melee again (the enemy taken away by hand): Shoot is still refused.
	state.get_model(enemy).out_of_action = true
	assert_string_contains(_shoot(b).error, "not allowed after Fight")


func test_undo_redo_and_replay_across_a_shot() -> void:
	state.get_model(b).set_markers(Markers.BLOOD, 2)
	var history_before: int = state.history.size()
	var shot: CommandResult = _shoot(b)
	assert_eq(shot.error, "")
	var events: Array[GameEvent] = shot.events
	events.append_array(AttackHelper.spend_nothing(state))
	assert_null(state.pending, "both rolls made")
	var first: Array[RollResult] = AttackHelper.results(events)
	var markers: int = state.get_model(b).marker_count(Markers.BLOOD)
	assert_true(state.undo_to(history_before))
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 2)
	assert_null(state.resolution)
	var replayed: Array[GameEvent] = []
	while state.can_redo():
		replayed.append_array(state.redo().events)
	var again: Array[RollResult] = AttackHelper.results(replayed)
	assert_eq(again.size(), first.size())
	for i: int in again.size():
		assert_eq(again[i].dice, first[i].dice, "the same dice on redo")
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), markers)
