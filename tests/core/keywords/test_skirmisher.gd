extends GutTest
## SKIRMISHER (ruling 9 of brief 010b): only while not in melee. Declared as
## a charge target, before the charge D6, its player rolls a D3 (through the
## dice service, in the tray) and may move it up to that far with the normal
## Move rules, rolls included, on the shared movement process, ending more
## than 1" from every enemy; or not move. Then the charge is worked out
## again towards the new position, interposing checked on the new route, and
## the charger rolls its D6. The declaration stands.

const E = GameEvent.Kind

var state: GameState
var c: int
var s: int


func before_each() -> void:
	state = GameState.new(1)
	c = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	s = AttackHelper.place_full(state, 1, Vector3(10, 0, 16), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"skirmisher")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, c)


## Declares the charge with the dice `faces` (the D3's die first).
func _declare(faces: Array[int]) -> CommandResult:
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, c, &"charge", s))
	assert_eq(result.error, "")
	return result


## Settles a contact choice, if one is asked, at first contact.
func _settle_contact() -> Array[GameEvent]:
	if state.pending != null and state.pending.kind == PendingDecision.Kind.CHARGE_CONTACT:
		return state.submit(ChooseContactCommand.new(0, state.pending.default_index)).events
	return []


func test_the_d3_is_rolled_before_the_charge_d6_and_the_move_offered() -> void:
	var result: CommandResult = _declare([5, 4])
	var kinds: Array[GameEvent.Kind] = GameEvent.kinds(result.events)
	assert_true(kinds.find(E.CHARGE_REACTION) > kinds.find(E.CHARGE_DECLARED))
	var rolls: Array[RollResult] = AttackHelper.results(result.events)
	assert_eq(rolls.size(), 1, "only the D3 so far")
	assert_eq(rolls[0].request.kind, RollRequest.Kind.D3)
	assert_eq(rolls[0].total, 3, "a 5 on the die is 3 on a D3")
	assert_eq(rolls[0].request.roller, 1, "the skirmisher's player rolls")
	var pending: PendingDecision = state.pending
	assert_eq(pending.kind, PendingDecision.Kind.MOVE)
	assert_eq(pending.player, 1)
	assert_eq(pending.model_id, s)
	assert_almost_eq(pending.budget, 3.0, 0.0001)
	assert_eq(pending.finish_label, "Don't move")
	assert_eq(String(pending.zones.describe()), "skirmish")


func test_the_charge_follows_it_to_where_it_moved() -> void:
	_declare([5, 4])
	var moved: CommandResult = state.submit(MoveCommand.new(1, s, [Vector3(10, 0, 19)] as Array[Vector3]))
	assert_eq(moved.error, "")
	assert_eq(state.get_model(s).position, Vector3(10, 0, 19))
	var rerouted: Array[GameEvent] = AttackHelper.of_kind(moved.events, E.CHARGE_REROUTED)
	assert_eq(rerouted.size(), 1)
	assert_eq(int(rerouted[0].data["target_id"]), s)
	var d6: Array[RollResult] = AttackHelper.rolls_of(moved.events, RollRequest.Kind.D6)
	assert_eq(d6.size(), 1, "then the charger rolls its D6")
	assert_eq(d6[0].request.roller, 0)
	_settle_contact()
	assert_true(MeleeZone.in_base_contact(state.get_model(c).position, state.get_model(c).base_radius_inches(), state.get_model(c).height_inches(), state.get_model(s)))
	assert_true(state.turn.charged.has(s))


func test_it_must_end_more_than_an_inch_from_every_enemy() -> void:
	_declare([5, 4])
	# Towards the charger: within 1" of it.
	assert_ne(state.execute(MoveCommand.new(1, s, [Vector3(10, 0, 12.0)] as Array[Vector3])), "")
	# Past a second enemy's zone.
	var other: int = AttackHelper.place(state, 0, Vector3(13.5, 0, 16), [&"hook_blade"] as Array[StringName])
	assert_ne(state.execute(MoveCommand.new(1, s, [Vector3(12.0, 0, 16)] as Array[Vector3])), "", "within 1\" of model %d" % other)
	assert_eq(state.execute(MoveCommand.new(1, s, [Vector3(10, 0, 18.5)] as Array[Vector3])), "")


func test_no_more_than_the_d3() -> void:
	_declare([1, 4])
	assert_almost_eq(state.pending.budget, 1.0, 0.0001)
	assert_ne(state.execute(MoveCommand.new(1, s, [Vector3(10, 0, 18)] as Array[Vector3])), "")


func test_it_may_not_move_and_the_charge_goes_on() -> void:
	_declare([6, 4])
	var stayed: CommandResult = state.submit(DeclineMoveCommand.new(1))
	assert_eq(stayed.error, "")
	assert_eq(state.get_model(s).position, Vector3(10, 0, 16))
	assert_eq(AttackHelper.of_kind(stayed.events, E.CHARGE_REROUTED).size(), 0, "the route is the same")
	assert_eq(AttackHelper.rolls_of(stayed.events, RollRequest.Kind.D6).size(), 1)
	_settle_contact()
	assert_true(state.turn.charged.has(s))


func test_steps_then_finish() -> void:
	_declare([6, 6])
	assert_eq(state.execute(MoveCommand.new(1, s, [Vector3(10, 0, 17)] as Array[Vector3])), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "2\" left")
	assert_almost_eq(state.pending.budget, 2.0, 0.0001)
	assert_eq(state.pending.finish_label, "Finish move")
	assert_ne(state.execute(EndActivationCommand.new(0, c)), "", "the charger waits")
	var done: CommandResult = state.submit(DeclineMoveCommand.new(1))
	assert_eq(AttackHelper.of_kind(done.events, E.CHARGE_REROUTED).size(), 1)
	assert_eq(AttackHelper.rolls_of(done.events, RollRequest.Kind.D6).size(), 1)


func test_not_triggered_in_melee() -> void:
	AttackHelper.place(state, 0, Vector3(10, 0, 17.3), [&"hook_blade"] as Array[StringName])
	var result: CommandResult = _declare([4, 4])
	assert_eq(AttackHelper.of_kind(result.events, E.CHARGE_REACTION).size(), 0)
	var rolls: Array[RollResult] = AttackHelper.results(result.events)
	assert_eq(rolls[0].request.kind, RollRequest.Kind.D6, "straight to the charge D6")


func test_not_triggered_when_down() -> void:
	state.get_model(s).down = true
	var result: CommandResult = _declare([4, 4])
	assert_eq(AttackHelper.of_kind(result.events, E.CHARGE_REACTION).size(), 0, "a Down model cannot move")


func test_an_interposer_after_the_move_is_charged_instead() -> void:
	var interposer: int = AttackHelper.place(state, 1, Vector3(13, 0, 13.5), [&"hook_blade"] as Array[StringName])
	var plan: ChargePlan = ChargePlanner.new(state, c).plan(s)
	assert_false(plan.interposed(), "out of the way at first")
	_declare([6, 6])
	var moved: CommandResult = state.submit(MoveCommand.new(1, s, [Vector3(13, 0, 16)] as Array[Vector3]))
	assert_eq(moved.error, "")
	var rerouted: GameEvent = AttackHelper.of_kind(moved.events, E.CHARGE_REROUTED)[0]
	assert_true(rerouted.data["interposed"])
	assert_eq(int(rerouted.data["target_id"]), interposer)
	assert_eq(int(rerouted.data["declared_id"]), s, "the declaration stands")
	_settle_contact()
	assert_true(state.turn.charged.has(interposer))


func test_the_move_makes_its_rolls_on_the_shared_process() -> void:
	state = GameState.new(1)
	AttackHelper.piece(state, Vector2(10, 16), Vector3(4, 3, 4))
	c = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	s = AttackHelper.place_full(state, 1, Vector3(10, 3, 16), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"skirmisher")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, c)
	state.dice = AttackHelper.LoadedDice.new([6, 1, 1, 1, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, c, &"charge", s)), "")
	var pending: PendingDecision = state.pending
	var field: ReachField = ReachField.new(state, s, pending.budget, ReachField.CELL_SIZE, Transitions.DescentMode.DROP, pending.zones)
	var path: Array[Vector3] = field.path_to(Vector3(10, 0, 18.8))
	assert_false(path.is_empty(), "off the block")
	var moved: CommandResult = state.submit(MoveCommand.new(1, s, path))
	assert_eq(moved.error, "")
	var injuries: Array[RollResult] = AttackHelper.rolls_of(moved.events, RollRequest.Kind.INJURY)
	assert_eq(injuries.size(), 1, "the drop of 3\" makes its injury roll")
	assert_eq(injuries[0].request.target_id, s)
	assert_eq(state.get_model(s).marker_count(Markers.BLOOD), 1)
	assert_eq(state.turn.active_model_id, c, "no activation ends: the skirmisher is not activating")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "0.2\" left after the drop")
	var finished: CommandResult = state.submit(DeclineMoveCommand.new(1))
	assert_eq(AttackHelper.rolls_of(finished.events, RollRequest.Kind.D6).size(), 1, "then the charge D6")


func test_undo_back_across_the_whole_reaction() -> void:
	var before: int = state.history.size()
	_declare([5, 4])
	state.execute(MoveCommand.new(1, s, [Vector3(10, 0, 19)] as Array[Vector3]))
	_settle_contact()
	assert_true(state.undo_to(before))
	assert_eq(state.get_model(s).position, Vector3(10, 0, 16))
	assert_eq(state.get_model(c).position, Vector3(10, 0, 10))
	assert_null(state.resolution)
	# The same again rolls the same (seeded dice, which undo restores).
	state.dice = Dice.new(7)
	assert_eq(state.execute(BeginActionCommand.new(0, c, &"charge", s)), "")
	var budget: float = state.pending.budget
	assert_true(state.undo())
	assert_eq(state.redo().error, "")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
	assert_almost_eq(state.pending.budget, budget, 0.0001)
	assert_true(state.resolution is ChargeResolution)
