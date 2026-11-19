extends GutTest
## Hands (rulings 17 to 20 of brief 010): melee and ranged hands are profile
## values (2 each by default); loading refuses a model whose items need more.
## Grenades take none; HELD takes one of each; a PISTOL also a melee hand;
## CUMBERSOME always two; STRONG carries one two-handed melee weapon in one
## hand unless it is CUMBERSOME (or the model negates CUMBERSOME).

var state: GameState


func before_each() -> void:
	state = GameState.new(1)


func _error(weapons: Array[StringName], equipment: Array[StringName] = [], keywords: Array[KeywordEntry] = [], melee_hands: int = 2, ranged_hands: int = 2) -> String:
	var profile: Profile = Profile.new(6.0, 0, 0, 0, weapons, equipment, keywords, melee_hands, ranged_hands)
	return state.execute(PlaceModelCommand.new(0, Vector3(10 + state.models.size() * 3, 0, 10), 32, 6.0, profile))


func _strong() -> Array[KeywordEntry]:
	return [AttackHelper.keyword(&"strong")]


func test_legal_and_illegal_loadouts() -> void:
	assert_eq(_error([&"bolt_carbine", &"trench_maul"]), "", "two hands of each")
	assert_eq(_error([&"hook_blade", &"parry_blade", &"snub_pistol"]), "", "two one-handed blades and a plain pistol")
	assert_eq(_error([&"trench_maul", &"hook_blade"]), "Its weapons and equipment take 3 melee hands; the model has 2.")
	assert_eq(_error([&"bolt_carbine", &"snub_pistol"]), "Its weapons and equipment take 3 ranged hands; the model has 2.")


func test_other_hand_counts_from_the_profile() -> void:
	assert_eq(_error([&"trench_maul", &"hook_blade"], [], [], 3), "", "three melee hands")
	assert_string_contains(_error([&"snub_pistol"], [], [], 2, 0), "1 ranged hands; the model has 0")


func test_the_profile_reads_hand_counts() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Profile = Profile.parse({
		"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0, "melee_hands": 4, "ranged_hands": 1},
		"weapons": [], "equipment": ["trench_shield"], "keywords": ["strong"],
	}, "Model", errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(profile.melee_hands, 4)
	assert_eq(profile.ranged_hands, 1)
	assert_eq(profile.equipment, [&"trench_shield"] as Array[StringName])
	assert_eq(profile.keywords[0].id(), &"strong")
	var defaults: Profile = Profile.parse({"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": []}, "Model", errors)
	assert_eq([defaults.melee_hands, defaults.ranged_hands], [2, 2])


func test_grenades_take_no_hand() -> void:
	assert_eq(_error([&"bolt_carbine", &"trench_maul", &"choke_grenade", &"choke_grenade"]), "")


func test_held_takes_one_of_each() -> void:
	assert_eq(_error([&"hook_blade", &"snub_pistol"], [&"trench_shield"]), "")
	assert_string_contains(_error([&"trench_maul"], [&"trench_shield"]), "3 melee hands")
	assert_string_contains(_error([&"bolt_carbine"], [&"trench_shield"]), "3 ranged hands")


func test_equipment_and_weapons_go_in_their_own_lists() -> void:
	assert_string_contains(_error([&"trench_shield"]), "is equipment")
	assert_string_contains(_error([], [&"hook_blade"]), "is a weapon")


func test_a_pistol_takes_a_melee_hand_too() -> void:
	assert_string_contains(_error([&"spur_pistol", &"trench_maul"]), "3 melee hands")
	assert_eq(_error([&"spur_pistol", &"hook_blade"]), "")


func test_strong_carries_one_two_handed_melee_weapon_in_one_hand() -> void:
	assert_eq(_error([&"trench_maul", &"hook_blade"], [], _strong()), "")
	assert_eq(_error([&"reaping_axe", &"burr_flail"], [], _strong()), "")
	assert_eq(_error([&"spur_pistol", &"trench_maul"], [], _strong()), "")
	assert_string_contains(_error([&"trench_maul", &"trench_maul"], [], _strong()), "3 melee hands", "only one of them")
	assert_string_contains(_error([&"bolt_carbine", &"snub_pistol"], [], _strong()), "3 ranged hands", "melee weapons only")


func test_cumbersome_always_takes_two_hands() -> void:
	assert_string_contains(_error([&"great_hammer", &"hook_blade"], [], _strong()), "3 melee hands", "even for a STRONG model")
	var negate: Array[KeywordEntry] = _strong()
	negate.append(AttackHelper.keyword(&"negate", [&"cumbersome"] as Array[StringName]))
	assert_eq(_error([&"great_hammer", &"hook_blade"], [], negate), "", "NEGATE CUMBERSOME with STRONG: one hand")


func test_table_data_with_too_many_hands_is_refused() -> void:
	var errors: PackedStringArray = TableSetup.apply_file(GameState.new(1), "res://data/tables/height_test_table.json")
	assert_eq(errors, PackedStringArray())
	var bad: GameState = GameState.new(1)
	var commands: Array[Command] = TableSetup.commands({"models": [
		{"player": 0, "at": [10, 0, 10], "base": 32, "profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": ["trench_maul"], "equipment": ["trench_shield"]},
	]})
	assert_string_contains(bad.execute(commands[0]), "3 melee hands")


func test_main_hand_a_two_handed_weapon_goes_first_and_is_main_hand() -> void:
	const R32: float = 0.62992126
	var a: int = AttackHelper.place_full(state, 0, Vector3(30, 0, 30), [&"hook_blade", &"trench_maul"] as Array[StringName], [], _strong())
	var b: int = AttackHelper.place(state, 1, Vector3(30 + 2 * R32 + 0.5, 0, 30), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"fight"))
	assert_eq(result.error, "")
	var started: Array[GameEvent] = AttackHelper.of_kind(result.events, GameEvent.Kind.ATTACK_STARTED)
	assert_eq(int(started[0].data["slot"]), 1, "the Trench Maul first, though listed second")
	assert_false(started[0].data["off_hand"])
	assert_true(started[1].data["off_hand"], "the Hook Blade is off-hand")
	assert_ne(b, -1)
