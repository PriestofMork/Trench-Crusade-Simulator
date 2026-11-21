extends GutTest
## Aim (ruling 7 of brief 011), on the invented Spotter: an action, once per
## activation, a risky success roll at +2 dice; on a success every ranged
## attack the model makes for the rest of this activation gets +2 dice (and
## not the next activation); on a failure the activation ends. Undo, redo and
## replay across it.

const E = GameEvent.Kind

var state: GameState
var spotter: int
var target: int


func before_each() -> void:
	state = GameState.new(1)
	spotter = _put(0, &"spotter", [&"snub_pistol"] as Array[StringName], Vector3(10, 0, 10))
	target = _put(1, &"drill_trooper", [&"hook_blade"] as Array[StringName], Vector3(16, 0, 10))
	TurnHelper.ready_to_act(state, spotter)


func _put(player: int, unit_id: StringName, items: Array[StringName], pos: Vector3) -> int:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(player, pos, unit_id, items)
	assert_eq(state.execute(place), "")
	return place.placed_model_id


func _aim(faces: Array[int]) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, spotter, AimAbility.ACTION))


func _shot_modifiers() -> Array[RollModifier]:
	var request: RollRequest = Attacks.attack_request(state, state.get_model(spotter), state.get_model(target), 0, Attacks.RANGED)
	return RollPipeline.modifiers_for(state, request)


func test_only_a_model_with_aim_has_the_action() -> void:
	var other: int = _put(0, &"drill_trooper", [&"snub_pistol"] as Array[StringName], Vector3(10, 0, 20))
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(other), AimAbility.ACTION), "Model %d does not have Aim." % other)
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(spotter), AimAbility.ACTION), "")
	assert_eq(state.rules.action(AimAbility.ACTION).label, "Aim")


func test_the_aim_roll_is_risky_with_two_more_dice() -> void:
	var result: CommandResult = _aim([6, 6, 6, 6])
	assert_eq(result.error, "")
	var requested: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ROLL_REQUESTED)
	assert_eq(requested.size(), 1)
	assert_true(requested[0].roll.request.risky)
	var aim: RollModifier = AttackHelper.modifier(requested[0].roll.modifiers, &"aim")
	assert_not_null(aim)
	assert_eq(aim.dice, 2)
	assert_eq(aim.label, "Aim")
	assert_null(AttackHelper.modifier(requested[0].roll.modifiers, &"ranged_characteristic"), "not an attack")


func test_a_success_gives_every_ranged_attack_two_more_dice_this_activation() -> void:
	assert_null(AttackHelper.modifier(_shot_modifiers(), &"aim"), "not before aiming")
	var result: CommandResult = _aim([6, 6, 6, 6])
	assert_true(AttackHelper.results(result.events)[0].is_success())
	assert_eq(state.turn.active_model_id, spotter)
	assert_true(state.turn.has_effect(&"aim"))
	assert_eq(AttackHelper.of_kind(result.events, E.EFFECT_GAINED).size(), 1)
	var aim: RollModifier = AttackHelper.modifier(_shot_modifiers(), &"aim")
	assert_not_null(aim, "the shot now gets Aim")
	assert_eq(aim.dice, 2)
	assert_eq(aim.label, "Aim")
	# The shot itself, through the pipeline.
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1, 1, 1])
	var shot: CommandResult = state.submit(BeginActionCommand.new(0, spotter, &"shoot", target))
	assert_eq(shot.error, "")
	var attack: GameEvent = AttackHelper.of_kind(shot.events, E.ROLL_REQUESTED)[0]
	assert_not_null(AttackHelper.modifier(attack.roll.modifiers, &"aim"), "in the tray's breakdown")
	var melee: RollRequest = Attacks.attack_request(state, state.get_model(spotter), state.get_model(target), 0, Attacks.MELEE)
	assert_null(AttackHelper.modifier(RollPipeline.modifiers_for(state, melee), &"aim"), "ranged attacks only")


func test_not_in_the_next_activation() -> void:
	_aim([6, 6, 6, 6])
	assert_eq(state.execute(EndActivationCommand.new(0, spotter)), "")
	assert_false(state.turn.has_effect(&"aim"))
	assert_null(AttackHelper.modifier(_shot_modifiers(), &"aim"))
	TurnHelper.ready_to_act(state, spotter)
	assert_eq(state.execute(BeginActionCommand.new(0, spotter, &"move")), "")
	assert_eq(state.turn.active_model_id, spotter, "its next activation")
	assert_null(AttackHelper.modifier(_shot_modifiers(), &"aim"), "Aim is gone")


func test_a_failure_ends_the_activation() -> void:
	var result: CommandResult = _aim([1, 1, 1, 1])
	assert_true(AttackHelper.results(result.events)[0].is_failure())
	assert_eq(state.turn.active_model_id, -1)
	assert_eq(String(AttackHelper.of_kind(result.events, E.ACTIVATION_ENDED)[0].data["reason"]), "failed risky roll")
	assert_false(state.turn.has_effect(&"aim"))


func test_once_per_activation() -> void:
	_aim([6, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, spotter, AimAbility.ACTION)), "Aim has already been used this activation.")


func test_undo_redo_and_replay_across_aim() -> void:
	_aim([6, 6, 6, 6])
	assert_true(state.turn.has_effect(&"aim"))
	assert_true(state.undo())
	assert_false(state.turn.has_effect(&"aim"))
	assert_null(AttackHelper.modifier(_shot_modifiers(), &"aim"))
	assert_eq(state.redo().error, "")
	assert_true(state.turn.has_effect(&"aim"), "the same dice again")
	assert_not_null(AttackHelper.modifier(_shot_modifiers(), &"aim"))
	# Replay: the seed and the command list give the same state.
	var replay: GameState = GameState.new(1)
	for command: Command in state.history:
		if command is BeginActionCommand and (command as BeginActionCommand).action_id == AimAbility.ACTION:
			replay.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6])
		assert_eq(replay.execute(command), "")
	assert_true(replay.turn.has_effect(&"aim"))
	assert_eq(replay.turn.active_model_id, spotter)
