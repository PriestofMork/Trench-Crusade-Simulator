extends GutTest
## HEAVY (ruling 12 of brief 010): at most one per model; no charge bonus (no
## D6, Movement only); move actions or shooting the HEAVY weapon in one
## activation, not both, both ways round; Dash counts as moving (confirmed
## for brief 010b), standing up does not. STRONG has NEGATE HEAVY (ruling 19).

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"heavy_gun", {"name": "Heavy Gun", "category": "ranged", "hands": 2, "range": 30, "keywords": ["heavy"]}),
		AttackHelper.weapon(&"heavy_pistol", {"name": "Heavy Pistol", "category": "ranged", "hands": 1, "range": 8, "keywords": ["heavy"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"heavy_gun", &"hook_blade"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(20, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _reason(action: StringName, model: int = -1) -> String:
	return BeginActionCommand.unavailable_reason(state, state.get_model(a if model == -1 else model), action)


func test_no_shoot_with_it_after_a_move_action() -> void:
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"move")), "")
	assert_string_contains(_reason(&"shoot"), "HEAVY: no Shoot with it after Move")


func test_no_move_action_after_shooting_it() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	assert_string_contains(_reason(&"move"), "HEAVY: no Move after shooting it")
	assert_ne(_reason(&"charge"), "", "Charge is a move action (and Shoot excludes it anyway)")
	assert_string_contains(_reason(&"dash"), "HEAVY: no Dash after shooting it", "Dash counts as moving")


func test_no_shoot_with_it_after_a_dash() -> void:
	state.dice = AttackHelper.LoadedDice.new([6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"dash")), "")
	assert_string_contains(_reason(&"shoot"), "HEAVY: no Shoot with it after Dash")
	assert_string_contains(Attacks.shot_error(state, state.get_model(a), 0, b), "HEAVY")


func test_strong_lifts_the_dash_rule_both_ways() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"strong")] as Array[KeywordEntry]
	state.dice = AttackHelper.LoadedDice.new([6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"dash")), "")
	assert_eq(_reason(&"shoot"), "", "no HEAVY for a STRONG model")
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	var other: int = AttackHelper.place_full(state, 0, Vector3(10, 0, 20), [&"heavy_gun"] as Array[StringName], [], [AttackHelper.keyword(&"strong")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, other)
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, other, &"shoot", b)), "")
	assert_eq(_reason(&"dash", other), "", "a STRONG model may Dash after shooting a HEAVY weapon")


func test_another_weapon_is_not_held_back() -> void:
	state.rules.items.add(AttackHelper.weapon(&"light_gun", {"name": "Light Gun", "category": "ranged", "hands": 1, "range": 12}))
	state.get_model(a).weapons = [&"heavy_pistol", &"light_gun"] as Array[StringName]
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"move")), "")
	assert_eq(_reason(&"shoot"), "", "the light gun may still be shot")
	assert_string_contains(Attacks.shot_error(state, state.get_model(a), 0, b), "HEAVY")


func test_standing_up_is_not_moving() -> void:
	state.get_model(a).down = true
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "", "stood up, then shoots")
	assert_true(state.turn.stood_up)


func test_a_heavy_model_charges_without_the_d6() -> void:
	state.get_model(b).position = Vector3(10 + 2 * R32 + 5.0, 0, 10)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"charge", b))
	assert_eq(result.error, "")
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.D6).size(), 0, "no charge D6")
	var distance: GameEvent = AttackHelper.of_kind(result.events, E.CHARGE_DISTANCE)[0]
	assert_almost_eq(float(distance.data["distance"]), 6.0, 0.0001, "Movement only")
	assert_eq(String(distance.data["no_bonus"]), "Heavy")
	assert_true(distance.data["reaches"])


func test_the_charge_plan_counts_movement_only() -> void:
	state.get_model(b).position = Vector3(10 + 2 * R32 + 8.0, 0, 10)
	var plan: ChargePlan = ChargePlanner.new(state, a).plan(b)
	assert_eq(plan.needed, ChargePlan.CANNOT_REACH, "8\" is beyond Movement 6 with no D6")


func test_at_most_one_heavy_item() -> void:
	var errors: PackedStringArray = PackedStringArray()
	AttackHelper.place_full(state, 0, Vector3(30, 0, 30), [&"heavy_pistol", &"heavy_pistol"] as Array[StringName], [], [], 0, 0, 0, errors)
	assert_eq(errors, PackedStringArray(["A model may carry at most 1 HEAVY item."]))


func test_strong_negates_heavy() -> void:
	var strong: Array[KeywordEntry] = [AttackHelper.keyword(&"strong")]
	var errors: PackedStringArray = PackedStringArray()
	var id: int = AttackHelper.place_full(state, 0, Vector3(30, 0, 30), [&"heavy_pistol", &"heavy_pistol"] as Array[StringName], [], strong, 0, 0, 0, errors)
	assert_eq(errors, PackedStringArray(), "NEGATE HEAVY: the one-per-model limit does not apply either")
	state.get_model(a).keywords = strong
	assert_true(Keywords.allows_charge_bonus(state, state.get_model(a)), "a STRONG model keeps its charge D6")
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"move")), "")
	assert_eq(_reason(&"shoot"), "", "and may move and shoot")
	assert_ne(id, -1)


func test_negate_heavy_on_any_model() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"negate", [&"heavy"] as Array[StringName])] as Array[KeywordEntry]
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"move")), "")
	assert_eq(_reason(&"shoot"), "")
