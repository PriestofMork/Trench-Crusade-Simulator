extends GutTest
## Keywords of melee attacks (brief 010): BLOCK (ruling 5) gives -1 die to a
## model that charged the owner this activation; CLEAVE (X) (6) makes X
## attacks, all main-hand for the main-hand weapon and all off-hand for an
## off-hand one, and applies to a free attack; a two-handed melee weapon is
## the main-hand attack and goes first (20).

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"cleave_blade", {"name": "Cleave Blade", "category": "melee", "hands": 1, "keywords": {"cleave": 2}}),
	] as Array[Weapon])


func _place(player: int, at: Vector3, weapons: Array[StringName], keywords: Array[KeywordEntry] = []) -> int:
	return AttackHelper.place_full(state, player, at, weapons, [], keywords)


## Answers every ATTACK_CHOICE with `pick` (slot, target) pairs in turn, else
## the first option; returns the events.
func _fight(model: int, picks: Array[Vector2i] = []) -> Array[GameEvent]:
	var result: CommandResult = state.submit(BeginActionCommand.new(state.get_model(model).player, model, &"fight"))
	assert_eq(result.error, "")
	var events: Array[GameEvent] = result.events
	for guard: int in 10:
		if state.pending == null or state.pending.kind != PendingDecision.Kind.ATTACK_CHOICE:
			break
		var option: Vector2i = picks.pop_front() if not picks.is_empty() else state.pending.attack_options[0]
		var chosen: CommandResult = state.submit(ChooseAttackCommand.new(state.pending.player, option.x, option.y))
		assert_eq(chosen.error, "")
		events.append_array(chosen.events)
	return events


func _started(events: Array[GameEvent]) -> Array[GameEvent]:
	return AttackHelper.of_kind(events, E.ATTACK_STARTED)


func test_cleave_makes_x_attacks_against_the_same_or_different_enemies() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"reaping_axe"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	var c: int = _place(1, Vector3(10, 0, 10 + 2 * R32 + 0.5), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var events: Array[GameEvent] = _fight(a, [Vector2i(0, b), Vector2i(0, c)] as Array[Vector2i])
	var started: Array[GameEvent] = _started(events)
	assert_eq(started.size(), 2, "CLEAVE 2")
	assert_eq([int(started[0].data["target_id"]), int(started[1].data["target_id"])], [b, c])
	assert_false(started[1].data["off_hand"], "all attacks of the main-hand weapon are main-hand")


func test_cleave_on_an_off_hand_weapon_is_all_off_hand() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade", &"cleave_blade"] as Array[StringName])
	_place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	var started: Array[GameEvent] = _started(_fight(a))
	assert_eq(started.size(), 3)
	assert_eq(int(started[0].data["slot"]), 0, "the Hook Blade first (main hand)")
	assert_true(started[1].data["off_hand"])
	assert_true(started[2].data["off_hand"])


func test_two_different_one_handed_weapons_the_player_picks_the_main_hand() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade", &"parry_blade"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(1, b)] as Array[Vector2i])
	var events: Array[GameEvent] = state.submit(ChooseAttackCommand.new(0, 1, b)).events
	var started: Array[GameEvent] = _started(events)
	assert_eq(int(started[0].data["slot"]), 1, "the Parry Blade as the main hand")
	assert_false(started[0].data["off_hand"])
	assert_eq(int(started[1].data["slot"]), 0)
	assert_true(started[1].data["off_hand"])


func test_a_strong_model_attacks_with_its_two_handed_weapon_first() -> void:
	var strong: Array[KeywordEntry] = [AttackHelper.keyword(&"strong")]
	var a: int = _place(0, Vector3(10, 0, 10), [&"burr_flail", &"reaping_axe"] as Array[StringName], strong)
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	assert_ne(a, -1, "two-handed and one-handed weapons fit a STRONG model's hands")
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")
	# Only one enemy, the axe must go first and its CLEAVE attacks stay with
	# it: no choice is asked at all.
	var started: Array[GameEvent] = _started(state.last_events)
	assert_null(state.pending)
	assert_eq(started.map(func(event: GameEvent) -> int: return int(event.data["slot"])), [1, 1, 0], "the axe twice, then the flail")
	assert_false(started[1].data["off_hand"], "the axe's second attack is main-hand")
	assert_true(started[2].data["off_hand"], "the flail is off-hand")


func test_a_cleave_sequence_keeps_its_weapon_only_the_target_is_chosen() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade", &"cleave_blade"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	var c: int = _place(1, Vector3(10, 0, 10 + 2 * R32 + 0.5), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(0, c), Vector2i(1, b), Vector2i(1, c)] as Array[Vector2i], "the first attack: any weapon")
	assert_eq(state.execute(ChooseAttackCommand.new(0, 1, b)), "", "the Cleave Blade first")
	assert_eq(state.pending.attack_options, [Vector2i(1, b), Vector2i(1, c)] as Array[Vector2i], "its second attack: the Cleave Blade, any target")
	assert_ne(state.execute(ChooseAttackCommand.new(0, 0, b)), "", "not the Hook Blade in the middle of the CLEAVE attacks")
	assert_eq(state.execute(ChooseAttackCommand.new(0, 1, c)), "")
	assert_eq(state.pending.attack_options, [Vector2i(0, b), Vector2i(0, c)] as Array[Vector2i], "then the Hook Blade's own attack")
	var last: Array[GameEvent] = _started(state.submit(ChooseAttackCommand.new(0, 0, b)).events)
	assert_true(last[0].data["off_hand"], "off-hand: the Cleave Blade was the main hand")
	assert_null(state.pending)


func test_cleave_applies_to_a_free_attack() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"reaping_axe"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"retreat"))
	assert_eq(result.error, "")
	var started: Array[GameEvent] = _started(result.events)
	assert_eq(started.size(), 2, "two free attacks with the Reaping Axe")
	for event: GameEvent in started:
		assert_eq(event.model_id, b)
		assert_true(event.data["free"])
		assert_false(event.data["off_hand"])
	assert_eq(state.pending.kind, PendingDecision.Kind.MOVE, "the retreat goes on")


func test_block_against_a_model_that_charged_the_owner() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 3.0, 0, 10), [&"parry_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"charge", b)), "")
	AttackHelper.spend_nothing(state)
	if state.pending != null and state.pending.kind == PendingDecision.Kind.CHARGE_CONTACT:
		assert_eq(state.execute(ChooseContactCommand.new(0, state.pending.default_index)), "")
	assert_true(state.turn.charged.has(b))
	var events: Array[GameEvent] = _fight(a)
	var roll: RollResult = AttackHelper.rolls_of(events, RollRequest.Kind.SUCCESS)[0]
	var line: RollModifier = AttackHelper.modifier(roll.modifiers, &"block")
	assert_eq(line.dice, -1)
	assert_string_contains(line.label, "Block")


func test_no_block_without_a_charge() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	var b: int = _place(1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"parry_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var roll: RollResult = AttackHelper.rolls_of(_fight(a), RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(roll.modifiers, &"block"))
	assert_ne(b, -1)


func test_a_shield_has_no_effect_on_attacks() -> void:
	var a: int = _place(0, Vector3(10, 0, 10), [&"hook_blade"] as Array[StringName])
	var b: int = AttackHelper.place_full(state, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName], [&"plank_shield"] as Array[StringName])
	assert_ne(b, -1)
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var roll: RollResult = AttackHelper.rolls_of(_fight(a), RollRequest.Kind.SUCCESS)[0]
	assert_eq(roll.modifiers.size(), 0)
