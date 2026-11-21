extends GutTest
## Brief 012, ruling 4: the seven glorious deeds of Claim No Man's Land,
## detected from core events: done, not done, once per player, Hold Your
## Ground only for the first. Then the cause data real attacks put on the
## events.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var m: MatchState
## Player 1: a Field Captain (ELITE) and two troopers; player 2: a Drill
## Veteran (ELITE) and two troopers.
var mine: Array[int]
var theirs: Array[int]
var events: Array[GameEvent]


func before_each() -> void:
	state = MatchHelper.start(MatchHelper.CLAIM,
		MatchHelper.warband(["field_captain", "drill_trooper", "drill_trooper"]),
		MatchHelper.warband(["drill_veteran", "drill_trooper", "drill_trooper"]), 4)
	MatchHelper.deploy(state)
	m = state.match_state
	mine = MatchHelper.ids_of(state, 0)
	theirs = MatchHelper.ids_of(state, 1)
	events = []


func _show(kind: GameEvent.Kind, player: int, model_id: int, data: Dictionary = {}) -> void:
	var event: GameEvent = GameEvent.new(kind, player, model_id, data)
	for source: VpSource in m.scenario.vp_sources:
		source.observe(state, m, event, events)


func _out(target: int, cause: int, kind: StringName, modifiers: Array = [], via_fall: bool = false) -> void:
	var data: Dictionary = {Cause.CAUSE_ID: cause, Cause.ATTACK_KIND: kind, Cause.ATTACK_MODIFIERS: modifiers}
	if via_fall:
		data[Cause.VIA_FALL] = true
	_show(E.MODEL_OUT_OF_ACTION, state.get_model(target).player, target, data)


func _done(deed: StringName, player: int) -> bool:
	return m.deed_done(deed, player)


func test_sniper() -> void:
	_out(theirs[0], mine[1], Attacks.RANGED, [&"long_range"])
	assert_false(_done(&"sniper", 0), "long range but no cover")
	_out(theirs[1], mine[1], Attacks.RANGED, [&"long_range", &"cover"])
	assert_false(_done(&"sniper", 0), "a TROOPER, not ELITE")
	_out(theirs[0], mine[1], Attacks.MELEE, [&"long_range", &"cover"])
	assert_false(_done(&"sniper", 0), "not a ranged attack")
	_out(theirs[0], mine[1], Attacks.RANGED, [&"long_range", &"cover"], true)
	assert_false(_done(&"sniper", 0), "through a fall, not the attack")
	_out(theirs[0], mine[1], Attacks.RANGED, [&"ranged_characteristic", &"long_range", &"cover"])
	assert_true(_done(&"sniper", 0), "ELITE, ranged, long range and cover")
	assert_false(_done(&"sniper", 1))
	assert_eq(MatchHelper.of_kind(events, E.DEED_COMPLETED).size(), 1)


func test_lord_of_war() -> void:
	_out(theirs[0], mine[0], Attacks.MELEE)
	assert_false(_done(&"lord_of_war", 0), "one so far")
	_show(E.TURN_STARTED, -1, -1, {"turn": 2})
	_out(theirs[1], mine[0], Attacks.MELEE)
	assert_false(_done(&"lord_of_war", 0), "the first was last turn")
	_out(theirs[2], mine[1], Attacks.MELEE)
	assert_false(_done(&"lord_of_war", 0), "a different model")
	_out(theirs[2], mine[0], Attacks.RANGED)
	assert_false(_done(&"lord_of_war", 0), "not in melee")
	_out(theirs[2], mine[0], Attacks.MELEE)
	assert_true(_done(&"lord_of_war", 0), "two in melee by one model this turn")


func test_cast_them_down() -> void:
	_show(E.MODEL_FELL, 1, theirs[0], {"height": 2.9, Cause.CAUSE_ID: mine[0]})
	assert_false(_done(&"cast_them_down", 0), "under 3\"")
	_show(E.MODEL_FELL, 1, theirs[0], {"height": 4.0})
	assert_false(_done(&"cast_them_down", 0), "nobody made it fall (a failed jump)")
	_show(E.MODEL_FELL, 0, mine[1], {"height": 4.0, Cause.CAUSE_ID: mine[0]})
	assert_false(_done(&"cast_them_down", 0), "its own model")
	_show(E.MODEL_FELL, 1, theirs[0], {"height": 3.0, Cause.CAUSE_ID: mine[0], Cause.VIA_FALL: true})
	assert_true(_done(&"cast_them_down", 0), "3\" or more, caused by player 1's model")


func test_bloodletting() -> void:
	_show(E.INJURY_APPLIED, 1, theirs[0], {"blood_before": 4, "blood_after": 5, Cause.CAUSE_ID: mine[0]})
	assert_false(_done(&"bloodletting", 0), "the fifth")
	_show(E.INJURY_APPLIED, 1, theirs[0], {"blood_before": 5, "blood_after": 6, Cause.CAUSE_ID: mine[0], Cause.VIA_FALL: true})
	assert_false(_done(&"bloodletting", 0), "a fall's injury, not the attack")
	_show(E.INJURY_APPLIED, 1, theirs[0], {"blood_before": 5, "blood_after": 6})
	assert_false(_done(&"bloodletting", 0), "no attack placed it")
	_show(E.MARKERS_GAINED, 1, theirs[0], {"marker": Markers.BLOOD, "blood_before": 5, "blood_after": 6, Cause.CAUSE_ID: mine[0]})
	assert_true(_done(&"bloodletting", 0), "a weapon keyword's marker from the attack places the sixth")
	_show(E.INJURY_APPLIED, 0, mine[0], {"blood_before": 6, "blood_after": 6, Cause.CAUSE_ID: theirs[0]})
	assert_false(_done(&"bloodletting", 1), "already at six: not the sixth")


func test_hold_your_ground_only_for_the_first() -> void:
	_show(E.MORALE_RESULT, 1, -1, {"passed": false})
	assert_false(_done(&"hold_your_ground", 1))
	_show(E.MORALE_RESULT, 1, -1, {"passed": true})
	assert_true(_done(&"hold_your_ground", 1), "the first to pass")
	_show(E.MORALE_RESULT, 0, -1, {"passed": true})
	assert_false(_done(&"hold_your_ground", 0), "only the first warband")


func test_suicidal_bravery() -> void:
	_show(E.CHARGED, 0, mine[0], {"charged": [theirs[0]]})
	assert_false(_done(&"suicidal_bravery", 0))
	_show(E.CHARGED, 1, theirs[0], {"charged": [mine[0], mine[1]]})
	assert_true(_done(&"suicidal_bravery", 1), "two enemies with one charge")


func test_resist_and_bite() -> void:
	_show(E.ACTIVATION_STARTED, 0, mine[0])
	_out(theirs[0], mine[0], Attacks.MELEE)
	assert_false(_done(&"resist_and_bite", 0), "it did not begin Down")
	_show(E.ACTIVATION_ENDED, 0, mine[0])
	_show(E.ACTIVATION_STARTED, 0, mine[1])
	_show(E.MODEL_STOOD_UP, 0, mine[1])
	_show(E.ACTIVATION_ENDED, 0, mine[1])
	_out(theirs[1], mine[1], Attacks.RANGED)
	assert_false(_done(&"resist_and_bite", 0), "after its activation")
	_show(E.ACTIVATION_STARTED, 0, mine[1])
	_show(E.MODEL_STOOD_UP, 0, mine[1])
	_out(theirs[1], mine[0], Attacks.RANGED)
	assert_false(_done(&"resist_and_bite", 0), "another model's")
	_out(theirs[1], mine[1], Attacks.RANGED)
	assert_true(_done(&"resist_and_bite", 0), "began Down, took an enemy Out of Action")


func test_each_player_once_and_one_vp_each_at_the_end() -> void:
	_show(E.CHARGED, 0, mine[0], {"charged": [theirs[0], theirs[1]]})
	_show(E.CHARGED, 0, mine[1], {"charged": [theirs[0], theirs[1]]})
	assert_eq(MatchHelper.of_kind(events, E.DEED_COMPLETED).size(), 1, "once per player")
	_show(E.CHARGED, 1, theirs[0], {"charged": [mine[0], mine[1]]})
	assert_true(_done(&"suicidal_bravery", 1), "the other player may do it too")
	_show(E.MORALE_RESULT, 0, -1, {"passed": true})
	var before: Array[int] = m.vp.duplicate()
	for source: VpSource in m.scenario.vp_sources:
		source.end_of_game(state, m, events)
	assert_eq(m.vp[0] - before[0], 2, "Suicidal Bravery and Hold Your Ground: 1 VP each")
	assert_eq(m.vp[1] - before[1], 1)


func test_deeds_are_kept_across_undo() -> void:
	MatchHelper.choose_first(state, 0)
	var scored: Array[GameEvent] = MatchHelper.run(state, SetDownOverride.new(mine[0], true)).events
	assert_eq(scored.size(), 1)
	m.deeds[&"sniper"] = [true, false]
	assert_true(state.undo())
	assert_false(state.match_state.deed_done(&"sniper", 0), "undo restores the deeds as they were")


# --- The cause data on real events ---------------------------------------------


func test_an_attack_puts_its_cause_on_out_of_action() -> void:
	var table: GameState = GameState.new(1)
	var a: int = AttackHelper.place(table, 0, Vector3(10, 0, 10), [&"snub_pistol", &"hook_blade"] as Array[StringName])
	var b: int = AttackHelper.place(table, 1, Vector3(14, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(table, a)
	table.dice = AttackHelper.LoadedDice.new([6, 5, 6, 6])
	var shot: Array[GameEvent] = table.submit(BeginActionCommand.new(0, a, &"shoot", b)).events
	shot.append_array(AttackHelper.spend_nothing(table))
	var out: Array[GameEvent] = AttackHelper.of_kind(shot, E.MODEL_OUT_OF_ACTION)
	assert_eq(out.size(), 1)
	assert_eq(int(out[0].data[Cause.CAUSE_ID]), a)
	assert_eq(out[0].data[Cause.ATTACK_KIND], Attacks.RANGED)
	assert_true(out[0].data.has(Cause.ATTACK_MODIFIERS))
	var injury: GameEvent = AttackHelper.of_kind(shot, E.INJURY_APPLIED)[0]
	assert_eq(int(injury.data[Cause.CAUSE_ID]), a)
	assert_eq(int(injury.data["blood_before"]), 0)


func test_the_attack_rolls_modifiers_reach_the_out_of_action_event() -> void:
	var table: GameState = GameState.new(1)
	AttackHelper.piece(table, Vector2(24, 10), Vector3(0.75, 0.5, 2))
	var a: int = AttackHelper.place(table, 0, Vector3(10, 0, 10))
	var b: int = AttackHelper.place(table, 1, Vector3(24.375 + R32 + 0.01, 0, 10))
	TurnHelper.ready_to_act(table, a)
	table.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6, 6, 6])
	var shot: Array[GameEvent] = table.submit(BeginActionCommand.new(0, a, &"shoot", b)).events
	shot.append_array(AttackHelper.spend_nothing(table))
	var attack_roll: RollResult = AttackHelper.rolls_of(shot, RollRequest.Kind.SUCCESS)[0]
	var out: Array[GameEvent] = AttackHelper.of_kind(shot, E.MODEL_OUT_OF_ACTION)
	assert_eq(out.size(), 1)
	var modifiers: Array = out[0].data[Cause.ATTACK_MODIFIERS]
	for source: StringName in AttackHelper.sources(attack_roll.modifiers):
		assert_true(modifiers.has(source), "the attack roll's %s" % source)
	assert_true(modifiers.has(&"long_range"), "14\" with a 22\" carbine: long range")
	assert_true(modifiers.has(&"cover"), "behind the sandbag: cover")


func test_a_fall_from_an_attacks_down_result_is_the_attackers() -> void:
	var table: GameState = GameState.new(1)
	AttackHelper.piece(table, Vector2(20, 20), Vector3(4, 3, 4))
	var attacker: int = AttackHelper.place(table, 0, Vector3(19.9, 3, 20), [&"hook_blade"] as Array[StringName])
	var target: int = AttackHelper.place(table, 1, Vector3(19.9 + 2 * R32 + 0.04, 3, 20), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(table, attacker)
	# Attack 11, injury 7 (Down), the ledge roll fails, the fall's injury roll.
	table.dice = AttackHelper.LoadedDice.new([6, 5, 4, 3, 1, 1, 1, 1, 1])
	var fight: Array[GameEvent] = table.submit(BeginActionCommand.new(0, attacker, &"fight")).events
	fight.append_array(AttackHelper.spend_nothing(table))
	var fell: Array[GameEvent] = AttackHelper.of_kind(fight, E.MODEL_FELL)
	assert_eq(fell.size(), 1, "the failed ledge roll falls")
	assert_eq(int(fell[0].data[Cause.CAUSE_ID]), attacker, "the model whose attack made the Down result")
	assert_true(fell[0].data[Cause.VIA_FALL])
	assert_almost_eq(float(fell[0].data["height"]), 3.0, 0.001)
	var injuries: Array[GameEvent] = AttackHelper.of_kind(fight, E.INJURY_APPLIED)
	assert_eq(injuries.size(), 2)
	assert_true(injuries[1].data.get(Cause.VIA_FALL, false), "the fall's injury carries the cause on")
	var deed: CastThemDownDeed = VpRegistry.standard().create(&"cast_them_down") as CastThemDownDeed
	var record: MatchState = MatchState.new()
	var out: Array[GameEvent] = []
	deed.observe(table, record, fell[0], out)
	assert_true(record.deed_done(&"cast_them_down", 0), "Cast Them Down from the real event")
	assert_true(table.get_model(target).down)


func test_a_model_down_at_the_start_of_its_activation_says_so() -> void:
	MatchHelper.choose_first(state, 0)
	MatchHelper.run(state, SetDownOverride.new(mine[0], true))
	var started: Array[GameEvent] = MatchHelper.run(state, BeginActionCommand.new(0, mine[0], &"move")).events
	var kinds: Array[GameEvent.Kind] = GameEvent.kinds(started)
	assert_lt(kinds.find(E.ACTIVATION_STARTED), kinds.find(E.MODEL_STOOD_UP), "Down at the start of the activation")
	assert_eq(m.scratch_of(&"resist_and_bite").get("began_down"), true, "Resist and Bite saw it")
