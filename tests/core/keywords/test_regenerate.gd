extends GutTest
## REGENERATE (X) (ruling 6 of brief 010b, ruling 10 of brief 011): at the
## start of the model's activation, before its first action, it removes up to
## X of its blood markers (no more than it has), automatically: no prompt.
## Never for a GOLEM. Infection markers stay.

const E = GameEvent.Kind

var state: GameState
var r: int


func before_each() -> void:
	state = GameState.new(1)
	r = AttackHelper.place_full(state, 0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"regenerate", 2)] as Array[KeywordEntry])
	AttackHelper.place(state, 1, Vector3(30, 0, 30))
	TurnHelper.ready_to_act(state, r)


func _model() -> ModelState:
	return state.get_model(r)


func test_removes_at_activation_start_with_no_prompt() -> void:
	_model().set_markers(Markers.BLOOD, 3)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, r, &"move"))
	assert_eq(result.error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 1, "two removed")
	var removed: Array[GameEvent] = AttackHelper.of_kind(result.events, E.MARKERS_REMOVED)
	assert_eq(removed.size(), 1)
	assert_eq(int(removed[0].data["count"]), 2)
	assert_eq(String(removed[0].data["reason"]), "Regenerate (2)")
	assert_eq(removed[0].data["keyword"], &"regenerate", "the tray shows it as a Regenerate line")
	var kinds: Array = result.events.map(func(event: GameEvent) -> GameEvent.Kind: return event.kind)
	assert_lt(kinds.find(E.MARKERS_REMOVED), kinds.find(E.ACTION_STARTED), "before the action")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "the Move goes on at once")
	assert_eq(state.turn.actions_used, [&"move"] as Array[StringName])


func test_never_more_than_it_has() -> void:
	_model().set_markers(Markers.BLOOD, 1)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, r, &"move"))
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(int(AttackHelper.of_kind(result.events, E.MARKERS_REMOVED)[0].data["count"]), 1)


func test_nothing_without_blood_markers() -> void:
	_model().set_markers(Markers.INFECTION, 2)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, r, &"move"))
	assert_eq(AttackHelper.of_kind(result.events, E.MARKERS_REMOVED).size(), 0)
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
	assert_eq(_model().marker_count(Markers.INFECTION), 3, "infection grows as usual")


func test_infection_markers_stay() -> void:
	_model().set_markers(Markers.BLOOD, 2)
	_model().set_markers(Markers.INFECTION, 2)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(_model().marker_count(Markers.INFECTION), 3, "infection markers are not blood markers")


func test_a_charge_goes_straight_on() -> void:
	var enemy: int = AttackHelper.place(state, 1, Vector3(10, 0, 15))
	_model().set_markers(Markers.BLOOD, 2)
	state.dice = AttackHelper.LoadedDice.new([6])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, r, &"charge", enemy))
	assert_eq(result.error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(AttackHelper.of_kind(result.events, E.CHARGE_DECLARED).size(), 1)


func test_ending_the_activation_at_once_still_regenerates() -> void:
	_model().set_markers(Markers.BLOOD, 2)
	var result: CommandResult = state.submit(EndActivationCommand.new(0, r))
	assert_eq(result.error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(AttackHelper.of_kind(result.events, E.ACTIVATION_ENDED).size(), 1)
	assert_eq(state.turn.active_model_id, -1)


func test_never_for_a_golem() -> void:
	var golem: int = AttackHelper.place_full(state, 0, Vector3(20, 0, 10), [&"hook_blade"] as Array[StringName], [], [
		AttackHelper.keyword(&"regenerate", 2), AttackHelper.keyword(&"golem"),
	] as Array[KeywordEntry])
	state.get_model(golem).set_markers(Markers.BLOOD, 3)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, golem, &"move"))
	assert_eq(result.error, "")
	assert_eq(state.get_model(golem).marker_count(Markers.BLOOD), 3)
	assert_eq(AttackHelper.of_kind(result.events, E.MARKERS_REMOVED).size(), 0)


func test_undo_and_redo() -> void:
	_model().set_markers(Markers.BLOOD, 3)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	assert_eq(_model().marker_count(Markers.BLOOD), 1)
	assert_true(state.undo())
	assert_eq(_model().marker_count(Markers.BLOOD), 3)
	assert_eq(state.turn.active_model_id, -1)
	assert_eq(state.redo().error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 1)
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
