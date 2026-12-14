extends GutTest
## Brief 026: the ten new glorious deeds of the random scenarios (Cast Them
## Down and Bloodletting are tested with Claim No Man's Land), each fed the
## core events it watches.

const E = GameEvent.Kind

var state: GameState
var m: MatchState
var mine: Array[int]
var theirs: Array[int]
var events: Array[GameEvent]
var deed: VpSource


func before_each() -> void:
	state = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper"]),
		MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper"]), 4)
	MatchHelper.deploy(state)
	m = state.match_state
	mine = MatchHelper.ids_of(state, 0)
	theirs = MatchHelper.ids_of(state, 1)
	events = []


func _use(id: StringName) -> void:
	deed = VpRegistry.standard().create(id)
	deed.configure({"vp": 10}, String(id), PackedStringArray())


func _show(kind: GameEvent.Kind, player: int, model_id: int, data: Dictionary = {}) -> void:
	deed.observe(state, m, GameEvent.new(kind, player, model_id, data), events)


func _out(target: int, cause: int, kind: StringName, modifiers: Array = [], extra: Dictionary = {}) -> void:
	var data: Dictionary = {Cause.CAUSE_ID: cause, Cause.ATTACK_KIND: kind, Cause.ATTACK_MODIFIERS: modifiers}
	data.merge(extra)
	_show(E.MODEL_OUT_OF_ACTION, state.get_model(target).player, target, data)


func _roll(kind: RollRequest.Kind, actor: int, target: int, risky: bool, success: bool, context: Dictionary = {}) -> void:
	var request: RollRequest = RollRequest.new(kind, state.get_model(actor).player)
	request.actor_id = actor
	request.target_id = target
	request.context = context
	var result: RollResult = RollResult.new()
	result.request = request
	result.risky = risky
	result.outcome = RollResult.Outcome.SUCCESS if success else RollResult.Outcome.FAILURE
	var event: GameEvent = GameEvent.new(E.ROLL_RESOLVED, request.roller, actor)
	event.result = result
	deed.observe(state, m, event, events)


func _done(player: int = 0) -> bool:
	return m.deed_done(deed.id, player)


func test_risk_it_all() -> void:
	_use(&"risk_it_all")
	state.turn.active_model_id = mine[0]
	_roll(RollRequest.Kind.SUCCESS, mine[0], -1, true, true)
	_roll(RollRequest.Kind.SUCCESS, mine[0], -1, false, true)
	_roll(RollRequest.Kind.SUCCESS, mine[0], -1, true, false)
	assert_false(_done(), "one risky roll passed")
	_show(E.ACTIVATION_STARTED, 0, mine[0])
	_roll(RollRequest.Kind.SUCCESS, mine[0], -1, true, true)
	assert_false(_done(), "a new activation starts again")
	_roll(RollRequest.Kind.SUCCESS, mine[0], -1, true, true)
	assert_true(_done(), "two risky rolls passed in one activation")


func test_live_dangerously() -> void:
	_use(&"live_dangerously")
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[0]]})
	_show(E.RETREAT_STARTED, 0, mine[1], {"enemies": [theirs[0]]})
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[0]], "puppet": true})
	assert_false(_done(), "two models, and a Puppet Master's move")
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[1]]})
	assert_true(_done())


func test_killer_instinct() -> void:
	_use(&"killer_instinct")
	_out(theirs[0], mine[0], Attacks.MELEE)
	_out(theirs[1], mine[0], Attacks.RANGED)
	assert_false(_done(), "one in melee")
	_show(E.TURN_STARTED, -1, -1, {"turn": 2})
	_out(theirs[2], mine[0], Attacks.MELEE)
	assert_true(_done(), "two in melee in the game, not the same turn")


func test_no_escape() -> void:
	_use(&"no_escape")
	var charger: ModelState = state.get_model(mine[0])
	state.rules.sight = Sight.new()
	_show(E.ACTIVATION_STARTED, 0, mine[0], {"at": charger.position})
	_show(E.CHARGED, 0, mine[0], {"charged": [theirs[0]]})
	assert_true(_done(), "it could not see the target when its activation started")
	_use(&"no_escape")
	m.deeds.clear()
	state.rules.sight = AlwaysSight.new()
	_show(E.ACTIVATION_STARTED, 0, mine[0], {"at": charger.position})
	_show(E.CHARGED, 0, mine[0], {"charged": [theirs[0]]})
	assert_false(_done(), "it could see it")


func test_show_of_mercy() -> void:
	_use(&"show_of_mercy")
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[0]]})
	assert_false(_done(), "the enemy is standing")
	state.get_model(theirs[0]).down = true
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[0]]})
	assert_true(_done())


func test_reaper() -> void:
	_use(&"reaper")
	_out(theirs[0], mine[0], Attacks.MELEE)
	_out(theirs[1], mine[0], Attacks.RANGED, [], {Cause.VIA_FALL: true})
	assert_false(_done(), "two so far")
	_out(theirs[2], mine[0], Attacks.RANGED)
	assert_true(_done(), "three, any way")


func test_sharpshooter() -> void:
	_use(&"sharpshooter")
	_out(theirs[0], mine[0], Attacks.RANGED, [&"long_range"])
	_out(theirs[0], mine[0], Attacks.RANGED, [&"long_range", &"cover"], {Cause.BLAST: true})
	assert_false(_done(), "no cover; a BLAST attack")
	_out(theirs[1], mine[0], Attacks.RANGED, [&"long_range", &"cover"])
	assert_true(_done(), "any enemy model, not only ELITE")


func test_feigned_retreat() -> void:
	_use(&"feigned_retreat")
	state.turn.active_model_id = mine[0]
	_show(E.ACTIVATION_STARTED, 0, mine[0])
	_show(E.RETREAT_STARTED, 0, mine[0], {"enemies": [theirs[0]]})
	_roll(RollRequest.Kind.INJURY, mine[0], theirs[1], false, false, {Attacks.ATTACK_KIND: Attacks.RANGED})
	_roll(RollRequest.Kind.INJURY, mine[0], theirs[0], false, false, {Attacks.ATTACK_KIND: Attacks.MELEE})
	assert_false(_done(), "another enemy; a melee attack")
	_roll(RollRequest.Kind.INJURY, mine[0], theirs[0], false, false, {Attacks.ATTACK_KIND: Attacks.RANGED})
	assert_true(_done(), "shot the enemy it retreated from")


func test_fickle_luck() -> void:
	_use(&"fickle_luck")
	var roll: ActiveRoll = ActiveRoll.new(RollRequest.success(1, theirs[0], &"dash", true, "Dash"))
	var event: GameEvent = GameEvent.new(E.ROLL_CHOICE_MADE, 0, theirs[0], {"provider": &"blood", "keys": [&"blood", &"infection"], "amounts": [1, 2]})
	event.roll = roll
	deed.observe(state, m, event, events)
	assert_false(_done(), "one blood marker (and two infection)")
	event.data["amounts"] = [2, 0]
	deed.observe(state, m, event, events)
	assert_true(_done(), "two blood markers on an enemy's success roll")


func test_head_hunter() -> void:
	_use(&"head_hunter")
	_out(theirs[0], mine[0], Attacks.RANGED)
	_out(theirs[1], mine[0], Attacks.MELEE)
	_out(theirs[2], mine[1], Attacks.RANGED)
	assert_false(_done())
	_out(theirs[1], mine[0], Attacks.RANGED)
	assert_true(_done(), "two ranged by one model")
	assert_eq(MatchHelper.of_kind(events, E.DEED_COMPLETED).size(), 1)
