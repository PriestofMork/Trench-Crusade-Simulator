extends GutTest
## REGENERATE (X) (ruling 6 of brief 010b): at the start of the model's
## activation, before its first action, its player may remove up to X of its
## blood markers: a pending decision offering 0 to X (no more than it has),
## only asked when it has any. Infection markers stay.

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


func test_asks_at_activation_start_before_the_action() -> void:
	_model().set_markers(Markers.BLOOD, 3)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, r, &"move"))
	assert_eq(result.error, "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ACTIVATION_CHOICE)
	assert_eq(state.pending.player, 0)
	assert_eq(state.pending.amount_max, 2)
	assert_eq(state.turn.active_model_id, r, "the activation has started")
	assert_eq(AttackHelper.of_kind(result.events, E.ACTION_STARTED).size(), 0, "the action waits")
	assert_ne(state.execute(BeginActionCommand.new(0, r, &"dash")), "", "nothing else until it is answered")
	var answered: CommandResult = state.submit(ActivationChoiceCommand.new(0, 2))
	assert_eq(answered.error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 1)
	var removed: Array[GameEvent] = AttackHelper.of_kind(answered.events, E.MARKERS_REMOVED)
	assert_eq(removed.size(), 1)
	assert_eq(int(removed[0].data["count"]), 2)
	assert_eq(String(removed[0].data["reason"]), "Regenerate (2)")
	assert_eq(AttackHelper.of_kind(answered.events, E.ACTION_STARTED).size(), 1, "then the Move")
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
	assert_eq(state.turn.actions_used, [&"move"] as Array[StringName])


func test_never_more_than_x() -> void:
	_model().set_markers(Markers.BLOOD, 5)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	assert_ne(state.execute(ActivationChoiceCommand.new(0, 3)), "")
	assert_ne(state.execute(ActivationChoiceCommand.new(0, -1)), "")
	assert_ne(state.execute(ActivationChoiceCommand.new(1, 1)), "", "only its own player answers")
	assert_eq(state.execute(ActivationChoiceCommand.new(0, 0)), "", "removing none is allowed")
	assert_eq(_model().marker_count(Markers.BLOOD), 5)


func test_never_more_than_it_has() -> void:
	_model().set_markers(Markers.BLOOD, 1)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	assert_eq(state.pending.amount_max, 1)
	assert_ne(state.execute(ActivationChoiceCommand.new(0, 2)), "")
	assert_eq(state.execute(ActivationChoiceCommand.new(0, 1)), "")
	assert_eq(_model().marker_count(Markers.BLOOD), 0)


func test_not_asked_without_blood_markers() -> void:
	_model().set_markers(Markers.INFECTION, 2)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
	assert_eq(_model().marker_count(Markers.INFECTION), 3, "infection grows as usual")


func test_infection_markers_stay() -> void:
	_model().set_markers(Markers.BLOOD, 2)
	_model().set_markers(Markers.INFECTION, 2)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	state.execute(ActivationChoiceCommand.new(0, 2))
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(_model().marker_count(Markers.INFECTION), 3, "infection markers are not blood markers")


func test_a_held_charge_goes_on_once_answered() -> void:
	var enemy: int = AttackHelper.place(state, 1, Vector3(10, 0, 15))
	_model().set_markers(Markers.BLOOD, 2)
	state.dice = AttackHelper.LoadedDice.new([6])
	assert_eq(state.execute(BeginActionCommand.new(0, r, &"charge", enemy)), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ACTIVATION_CHOICE)
	var answered: CommandResult = state.submit(ActivationChoiceCommand.new(0, 1))
	assert_eq(AttackHelper.of_kind(answered.events, E.CHARGE_DECLARED).size(), 1)
	assert_true(state.turn.charged.has(enemy) or state.pending != null, "the charge went on")


func test_ending_the_activation_at_once_asks_first_then_ends() -> void:
	_model().set_markers(Markers.BLOOD, 2)
	assert_eq(state.execute(EndActivationCommand.new(0, r)), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ACTIVATION_CHOICE)
	var answered: CommandResult = state.submit(ActivationChoiceCommand.new(0, 2))
	assert_eq(_model().marker_count(Markers.BLOOD), 0)
	assert_eq(AttackHelper.of_kind(answered.events, E.ACTIVATION_ENDED).size(), 1)
	assert_eq(state.turn.active_model_id, -1)


func test_undo_and_redo_across_the_prompt() -> void:
	_model().set_markers(Markers.BLOOD, 3)
	state.execute(BeginActionCommand.new(0, r, &"move"))
	state.execute(ActivationChoiceCommand.new(0, 2))
	assert_true(state.undo())
	assert_eq(_model().marker_count(Markers.BLOOD), 3)
	assert_eq(state.pending.kind, PendingDecision.Kind.ACTIVATION_CHOICE)
	assert_true(state.resolution is ActivationStart)
	assert_true(state.undo())
	assert_eq(state.turn.active_model_id, -1)
	assert_eq(state.redo().error, "")
	assert_eq(state.redo().error, "")
	assert_eq(_model().marker_count(Markers.BLOOD), 1)
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE)
