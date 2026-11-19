extends GutTest
## Two Shoot actions (ruling 22 of brief 010) and grenades (ruling 21): a
## weapon with shoot_actions 2 gives a second Shoot that activation, with
## that weapon only; grenades are shot like ranged weapons, with a range.

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"burst_carbine", &"arc_caster", &"choke_grenade"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _shoot(slot: int) -> String:
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	return state.execute(BeginActionCommand.new(0, a, &"shoot", b, false, Transitions.DescentMode.DROP, slot))


func test_a_second_shoot_with_the_same_weapon() -> void:
	assert_eq(_shoot(0), "")
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"shoot"), "", "Shoot is available once more")
	assert_string_contains(_shoot(1), "The second Shoot must be with the Burst Carbine")
	assert_eq(_shoot(0), "")
	assert_eq(state.turn.shots, [0, 0] as Array[int])
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"shoot"), "already been used")


func test_a_second_shoot_may_leave_the_weapon_slot_out() -> void:
	assert_eq(_shoot(0), "")
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "", "the slot of the first Shoot")


func test_another_weapon_gives_no_second_shoot() -> void:
	assert_eq(_shoot(2), "")
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"shoot"), "already been used")


func test_undo_takes_the_shot_record_back() -> void:
	assert_eq(_shoot(0), "")
	assert_eq(_shoot(0), "")
	assert_true(state.undo())
	assert_eq(state.turn.shots, [0] as Array[int])


func test_a_grenade_is_shot_with_its_range() -> void:
	assert_eq(_shoot(2), "")
	var started: GameEvent = AttackHelper.of_kind(state.last_events, GameEvent.Kind.ATTACK_STARTED)[0]
	assert_eq(String(started.data["weapon"]), "Choke Grenade")
	state.undo()
	state.get_model(b).position = Vector3(22, 0, 10)
	assert_string_contains(_shoot(2), "out of range")
	assert_eq(state.get_model(a).weapon_slots(state.rules.weapons, Weapon.Kind.RANGED), [0, 1, 2] as Array[int], "grenades are shot like ranged weapons")
