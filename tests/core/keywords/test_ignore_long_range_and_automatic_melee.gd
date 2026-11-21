extends GutTest
## IGNORE LONG RANGE (ruling 11 of brief 011): the long range penalty does
## not apply. AUTOMATIC in melee (ruling 12): a weapon with AUTOMATIC and
## PISTOL makes one attack when used in melee; AUTOMATIC only applies to
## ranged attacks. Invented items: Flare Bomb (grenade, 8", IGNORE LONG
## RANGE), Choke Grenade (no such keyword), Chatter Pistol (PISTOL, AUTOMATIC 3).

const E = GameEvent.Kind
const R32: float = 0.62992126

var state: GameState


func before_each() -> void:
	state = GameState.new(1)


func _put(player: int, items: Array[StringName], pos: Vector3) -> int:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(player, pos, &"drill_trooper", items)
	assert_eq(state.execute(place), "")
	return place.placed_model_id


func _sources(attacker: int, target: int) -> Array[StringName]:
	var request: RollRequest = Attacks.attack_request(state, state.get_model(attacker), state.get_model(target), 0, Attacks.RANGED)
	return AttackHelper.sources(RollPipeline.modifiers_for(state, request))


func test_ignore_long_range_drops_the_long_range_penalty() -> void:
	var bomber: int = _put(0, [&"flare_bomb"] as Array[StringName], Vector3(10, 0, 10))
	var plain: int = _put(0, [&"choke_grenade"] as Array[StringName], Vector3(10, 0, 20))
	var far: int = _put(1, [&"hook_blade"] as Array[StringName], Vector3(10 + 2 * R32 + 5.0, 0, 10))
	var far_too: int = _put(1, [&"hook_blade"] as Array[StringName], Vector3(10 + 2 * R32 + 5.0, 0, 20))
	assert_true(Attacks.is_long_range(state.rules.items.get_item(&"flare_bomb"), state.get_model(bomber), state.get_model(far)), "5\" of 8\": long range")
	assert_false(_sources(bomber, far).has(&"long_range"), "Flare Bomb: no penalty")
	assert_true(_sources(plain, far_too).has(&"long_range"), "a plain grenade at long range has it")


func test_ignore_long_range_is_for_ranged_weapons_only() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(Weapon.parse(&"x", {"name": "X", "category": "melee", "hands": 1, "keywords": ["ignore_long_range"]}, "x.json", errors))
	assert_string_contains(errors[0], "cannot be on a melee")


func test_automatic_counts_for_ranged_attacks_only() -> void:
	var gunner: int = _put(0, [&"chatter_pistol"] as Array[StringName], Vector3(10, 0, 10))
	var pistol: Weapon = state.rules.items.get_item(&"chatter_pistol")
	var model: ModelState = state.get_model(gunner)
	assert_eq(Keywords.attack_count(pistol, model, Attacks.RANGED), 3)
	assert_eq(Keywords.attack_count(pistol, model, Attacks.MELEE), 1)


func test_an_automatic_pistol_makes_one_attack_in_a_fight() -> void:
	var gunner: int = _put(0, [&"chatter_pistol"] as Array[StringName], Vector3(10, 0, 10))
	var enemy: int = _put(1, [&"hook_blade"] as Array[StringName], Vector3(10 + 2 * R32 + 0.5, 0, 10))
	TurnHelper.ready_to_act(state, gunner)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, gunner, &"fight"))
	assert_eq(result.error, "")
	var events: Array[GameEvent] = result.events
	events.append_array(AttackHelper.spend_nothing(state))
	assert_eq(AttackHelper.of_kind(events, E.ATTACK_STARTED).size(), 1, "one melee attack")
	assert_null(state.pending, "no further attack to choose")
	assert_null(state.resolution)
	assert_ne(enemy, -1)


func test_an_automatic_pistol_shot_in_melee_still_makes_its_attacks() -> void:
	var gunner: int = _put(0, [&"chatter_pistol"] as Array[StringName], Vector3(10, 0, 10))
	var enemy: int = _put(1, [&"hook_blade"] as Array[StringName], Vector3(10 + 2 * R32 + 0.5, 0, 10))
	TurnHelper.ready_to_act(state, gunner)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, gunner, &"shoot", enemy))
	assert_eq(result.error, "")
	assert_eq(AttackHelper.of_kind(result.events, E.ATTACK_STARTED).size(), 3, "a ranged attack: all three, at the one enemy")
