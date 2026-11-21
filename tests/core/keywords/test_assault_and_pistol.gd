extends GutTest
## ASSAULT and PISTOL (rulings 3 and 13 of brief 010). ASSAULT: shooting with
## the weapon does not stop charging or fighting, and the other way round.
## PISTOL: a melee weapon too (a melee hand), shot in melee only at an enemy
## the model is in melee with and with no shooting-into-melee d6, using the
## better of Melee and Ranged as a melee attack; shooting and fighting with
## it in one activation is still blocked without ASSAULT.

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int
var c: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"plain_pistol", {"name": "Plain Pistol", "category": "ranged", "hands": 1, "range": 8, "keywords": ["pistol"]}),
		AttackHelper.weapon(&"assault_rifle", {"name": "Assault Rifle", "category": "ranged", "hands": 2, "range": 18, "keywords": ["assault"]}),
	] as Array[Weapon])
	# a and b in melee; c an enemy 4" away.
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"spur_pistol", &"hook_blade"] as Array[StringName], 32, 2, 0)
	b = AttackHelper.place(state, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	c = AttackHelper.place(state, 1, Vector3(10, 0, 10 + 2 * R32 + 4.0), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _shoot(target: int, slot: int = 0) -> CommandResult:
	return state.submit(BeginActionCommand.new(0, a, &"shoot", target, false, Transitions.DescentMode.DROP, slot))


func test_a_pistol_shoots_in_melee_at_the_enemy_it_is_in_melee_with() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var result: CommandResult = _shoot(b)
	assert_eq(result.error, "")
	assert_eq(AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE).size(), 0, "no shooting-into-melee d6")
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.D6).size(), 0)
	assert_eq(AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)[0].request.target_id, b)


func test_a_pistol_in_melee_cannot_shoot_another_enemy() -> void:
	assert_string_contains(_shoot(c).error, "can only shoot an enemy it is in melee with")


func test_a_weapon_without_pistol_cannot_be_shot_in_melee() -> void:
	state.get_model(a).weapons = [&"assault_rifle", &"hook_blade"] as Array[StringName]
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"shoot"), "In melee")


func test_a_pistol_out_of_melee_still_rolls_the_d6_into_melee() -> void:
	state.get_model(a).position = Vector3(10, 0, 30)
	var enemy: int = AttackHelper.place(state, 1, Vector3(10, 0, 24), [&"hook_blade"] as Array[StringName])
	var friend: int = AttackHelper.place(state, 0, Vector3(10 + 2 * R32 + 0.5, 0, 24), [&"hook_blade"] as Array[StringName])
	assert_true(MeleeZone.in_melee(state, state.get_model(enemy)))
	assert_ne(friend, -1)
	state.dice = AttackHelper.LoadedDice.new([6, 1, 1])
	var result: CommandResult = _shoot(enemy)
	assert_eq(result.error, "")
	assert_eq(AttackHelper.of_kind(result.events, E.SHOT_INTO_MELEE).size(), 1)


func test_a_pistol_counts_as_a_melee_weapon_using_the_better_characteristic() -> void:
	var model: ModelState = state.get_model(a)
	assert_eq(model.weapon_slots(state.rules.items, Weapon.Kind.MELEE), [0, 1] as Array[int], "the pistol and the blade")
	model.weapons = [&"spur_pistol"] as Array[StringName]
	var request: RollRequest = Attacks.attack_request(state, model, state.get_model(b), 0, Attacks.MELEE)
	var line: RollModifier = AttackHelper.modifier(RollPipeline.modifiers_for(state, request), &"melee_characteristic")
	assert_eq(line.dice, 2, "Ranged +2 beats Melee 0")
	assert_eq(line.label, "Pistol: Ranged, better than Melee")
	model.melee = 3
	line = AttackHelper.modifier(RollPipeline.modifiers_for(state, request), &"melee_characteristic")
	assert_eq(line.dice, 3)
	assert_eq(line.label, "Melee")
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "", "a model with only a pistol can Fight")


func test_shooting_and_fighting_with_a_pistol_needs_assault() -> void:
	state.get_model(a).weapons = [&"plain_pistol"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(_shoot(b).error, "")
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"fight"), "not allowed after Shoot")


func test_assault_lets_the_model_fight_after_shooting() -> void:
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	assert_eq(_shoot(b).error, "")
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"fight"), "")
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")


func test_assault_lets_the_model_shoot_after_fighting_with_that_weapon_only() -> void:
	state.get_model(a).weapons = [&"spur_pistol", &"plain_pistol"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")
	AttackHelper.spend_nothing(state)
	while state.pending != null and state.pending.kind == PendingDecision.Kind.ATTACK_CHOICE:
		var option: Vector2i = state.pending.attack_options[0]
		assert_eq(state.execute(ChooseAttackCommand.new(0, option.x, option.y)), "")
	assert_null(state.resolution)
	assert_string_contains(_shoot(b, 1).error, "cannot be shot after Fight")
	assert_eq(_shoot(b, 0).error, "", "the ASSAULT pistol")


func test_assault_lets_the_model_charge_after_shooting() -> void:
	state.get_model(b).position = Vector3(30, 0, 30)
	state.get_model(c).position = Vector3(26, 0, 10)
	state.get_model(a).weapons = [&"assault_rifle", &"hook_blade"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(_shoot(c).error, "")
	assert_eq(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"charge"), "")


func test_without_assault_no_charge_after_shooting() -> void:
	state.get_model(b).position = Vector3(30, 0, 30)
	state.get_model(c).position = Vector3(26, 0, 10)
	state.get_model(a).weapons = [&"bolt_carbine", &"hook_blade"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	assert_eq(_shoot(c).error, "")
	assert_string_contains(BeginActionCommand.unavailable_reason(state, state.get_model(a), &"charge"), "not allowed after Shoot")
