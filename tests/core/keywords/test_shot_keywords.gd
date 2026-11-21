extends GutTest
## Keywords of ranged attacks (brief 010): RELOAD (ruling 14) ends the
## activation after the Shoot, after all AUTOMATIC attacks; RISKY (15) makes
## the attack roll risky, ending the activation only on a failure;
## FLAMETHROWER (11) makes no attack roll and is never critical, with sight,
## range and shooting into melee still applying; SHOTGUN (16) moves the long
## range -1 die to the injury roll.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"reload_gun", {"name": "Reload Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["reload"]}),
		AttackHelper.weapon(&"auto_reload", {"name": "Auto Reload", "category": "ranged", "hands": 2, "range": 24, "keywords": {"automatic": 2, "reload": true}}),
		AttackHelper.weapon(&"risky_gun", {"name": "Risky Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["risky"]}),
		AttackHelper.weapon(&"risky_auto", {"name": "Risky Auto", "category": "ranged", "hands": 2, "range": 24, "keywords": {"automatic": 3, "risky": true}}),
		AttackHelper.weapon(&"flamer", {"name": "Flamer", "category": "ranged", "hands": 2, "range": 8, "keywords": ["flamethrower"]}),
		AttackHelper.weapon(&"crit_flamer", {"name": "Crit Flamer", "category": "ranged", "hands": 2, "range": 8, "keywords": ["flamethrower", "critical"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"reload_gun"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _shoot(weapon: StringName, faces: Array[int], target: int = -1) -> CommandResult:
	state.get_model(a).weapons = [weapon] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, a, &"shoot", b if target == -1 else target))


func _ended(events: Array[GameEvent]) -> Array[GameEvent]:
	return AttackHelper.of_kind(events, E.ACTIVATION_ENDED)


func test_reload_ends_the_activation_after_the_shoot() -> void:
	var result: CommandResult = _shoot(&"reload_gun", [1, 1])
	var ended: Array[GameEvent] = _ended(result.events)
	assert_eq(ended.size(), 1)
	assert_eq(String(ended[0].data["reason"]), "Reload (Reload Gun)")
	assert_eq(state.turn.active_model_id, -1)


func test_reload_waits_for_every_automatic_attack() -> void:
	var result: CommandResult = _shoot(&"auto_reload", [1, 1, 1, 1])
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 2)
	var kinds: Array[GameEvent.Kind] = GameEvent.kinds(result.events)
	assert_true(kinds.rfind(E.ACTIVATION_ENDED) > kinds.rfind(E.ATTACK_STARTED), "after the second attack")
	assert_eq(_ended(result.events).size(), 1)


func test_without_reload_the_activation_goes_on() -> void:
	state.rules.items.add(AttackHelper.weapon(&"plain_gun", {"name": "Plain Gun", "category": "ranged", "hands": 2, "range": 24}))
	var result: CommandResult = _shoot(&"plain_gun", [1, 1])
	assert_eq(_ended(result.events).size(), 0)
	assert_eq(state.turn.active_model_id, a)


func test_risky_makes_the_attack_roll_risky_and_a_failure_ends_the_activation() -> void:
	var result: CommandResult = _shoot(&"risky_gun", [1, 1])
	var roll: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0]
	assert_true(roll.risky)
	assert_eq(AttackHelper.modifier(roll.modifiers, &"risky").label, "Risky")
	assert_eq(String(_ended(result.events)[0].data["reason"]), "failed risky roll")


func test_risky_only_on_a_failure() -> void:
	var result: CommandResult = _shoot(&"risky_gun", [6, 5, 1, 1])
	assert_eq(_ended(result.events).size(), 0)
	assert_eq(state.turn.active_model_id, a)


func test_a_failed_risky_roll_loses_the_remaining_automatic_attacks() -> void:
	var result: CommandResult = _shoot(&"risky_auto", [1, 1, 1, 1, 1, 1])
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 1, "the activation ends after this attack")
	assert_eq(_ended(result.events).size(), 1)
	assert_null(state.resolution)


func test_a_flamethrower_makes_no_attack_roll() -> void:
	var result: CommandResult = _shoot(&"flamer", [3, 3])
	assert_eq(result.error, "")
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS).size(), 0)
	var hit: Array[GameEvent] = AttackHelper.of_kind(result.events, E.ATTACK_AUTO_HIT)
	assert_eq(hit.size(), 1)
	assert_eq(String(hit[0].data["keyword"]), "Flamethrower")
	var injury: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0]
	assert_false(injury.request.context[Attacks.CRITICAL], "never a critical")
	assert_eq(injury.total, 6)


func test_a_flamethrower_is_never_critical_even_with_critical() -> void:
	var result: CommandResult = _shoot(&"crit_flamer", [3, 3])
	var injury: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0]
	assert_eq(injury.modifiers.size(), 0, "no critical dice of either kind")


func test_a_flamethrower_still_needs_range_and_sight() -> void:
	state.get_model(b).position = Vector3(30, 0, 10)
	assert_string_contains(_shoot(&"flamer", []).error, "out of range")


func test_a_flamethrower_still_rolls_into_melee() -> void:
	AttackHelper.place(state, 0, Vector3(16, 0, 10 + 2 * R32 + 0.5), [&"hook_blade"] as Array[StringName])
	var result: CommandResult = _shoot(&"flamer", [5, 3, 3])
	assert_eq(AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE).size(), 1)
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_AUTO_HIT).size(), 1)


func test_shotgun_moves_long_range_to_the_injury_roll() -> void:
	# 8" edge to edge with a 12" Scattergun: long range.
	state.get_model(b).position = Vector3(10 + 2 * R32 + 8.0, 0, 10)
	var result: CommandResult = _shoot(&"scattergun", [6, 5, 3, 3])
	var attack: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(attack.modifiers, &"long_range"), "no -1 on the attack roll")
	var injury: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0]
	var line: RollModifier = AttackHelper.modifier(injury.modifiers, &"shotgun")
	assert_eq(line.label, "Shotgun: long range on injury")
	assert_eq(line.dice, -1)


func test_shotgun_at_short_range_changes_nothing() -> void:
	state.get_model(b).position = Vector3(10 + 2 * R32 + 4.0, 0, 10)
	var result: CommandResult = _shoot(&"scattergun", [6, 5, 3, 3])
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0].modifiers.size(), 0)


func test_long_range_still_counts_for_other_weapons() -> void:
	state.rules.items.add(AttackHelper.weapon(&"plain_gun", {"name": "Plain Gun", "category": "ranged", "hands": 2, "range": 12}))
	state.get_model(b).position = Vector3(10 + 2 * R32 + 8.0, 0, 10)
	var result: CommandResult = _shoot(&"plain_gun", [6, 5, 3, 3])
	assert_not_null(AttackHelper.modifier(AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0].modifiers, &"long_range"))
