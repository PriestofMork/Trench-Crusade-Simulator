extends GutTest
## The generic keywords of brief 013 (ruling 5), on invented items: +/-X
## DICE, +/-X INJURY DICE, +X INJURY MODIFIER, IGNORE COVER and COVER,
## GRENADE, SHIELD COMBO (CUMBERSOME with it), BAYONET LUG; items giving model
## keywords; weapons with a keyword not implemented are not used.

var state: GameState
var shooter: int
var target: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"t_gun", {"name": "T Gun", "category": "ranged", "hands": 1, "range": 24,
			"keywords": [{"dice": -1}, {"injury_dice": 1}, {"injury_modifier": 1}]}),
		AttackHelper.weapon(&"t_cover_gun", {"name": "T Cover Gun", "category": "ranged", "hands": 1, "range": 24, "keywords": ["ignore_cover"]}),
		AttackHelper.weapon(&"t_combo_gun", {"name": "T Combo Gun", "category": "ranged", "hands": 2, "range": 12, "keywords": ["shield_combo", "bayonet_lug"]}),
		AttackHelper.weapon(&"t_plain_gun", {"name": "T Plain Gun", "category": "ranged", "hands": 2, "range": 12}),
		AttackHelper.weapon(&"t_polearm", {"name": "T Polearm", "category": "melee", "hands": 2, "keywords": ["cumbersome", "shield_combo"]}),
		AttackHelper.weapon(&"t_shield", {"name": "T Shield", "category": "shield", "armour": 1, "keywords": ["held"]}),
		AttackHelper.weapon(&"t_bayonet", {"name": "T Bayonet", "category": "melee", "hands": 2, "keywords": ["cumbersome", "shield_combo"],
			"restrictions": [{"rule": "needs_item_keyword", "keyword": "bayonet_lug"}]}),
		AttackHelper.weapon(&"t_mask", {"name": "T Mask", "category": "equipment", "model_keywords": [{"negate": ["gas"]}, "cover"]}),
		AttackHelper.weapon(&"t_blast", {"name": "T Blast", "category": "grenade", "range": 6, "keywords": ["grenade"],
			"not_implemented": [{"kind": "keyword", "id": "blast", "name": "BLAST (2\")"}]}),
	] as Array[Weapon])
	shooter = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"t_gun", &"t_cover_gun"] as Array[StringName])
	target = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName])


func _attack(slot: int) -> Array[RollModifier]:
	return RollPipeline.modifiers_for(state, Attacks.attack_request(state, state.get_model(shooter), state.get_model(target), slot, Attacks.RANGED))


func _injury(weapon: StringName) -> Array[RollModifier]:
	var request: RollRequest = RollRequest.injury(0, shooter, target)
	request.weapon_id = weapon
	request.context = {Attacks.ATTACK_KIND: Attacks.RANGED, Attacks.CRITICAL: false}
	return RollPipeline.modifiers_for(state, request)


func test_dice_injury_dice_and_injury_modifier() -> void:
	var dice: RollModifier = AttackHelper.modifier(_attack(0), &"dice")
	assert_eq(dice.dice, -1)
	assert_eq(dice.label, "-1 Dice")
	var injury: Array[RollModifier] = _injury(&"t_gun")
	assert_eq(AttackHelper.modifier(injury, &"injury_dice").dice, 1)
	assert_eq(AttackHelper.modifier(injury, &"injury_modifier").total, 1, "a flat number on the total")
	assert_eq(AttackHelper.modifier(injury, &"injury_modifier").dice, 0)
	assert_null(AttackHelper.modifier(_injury(&"t_cover_gun"), &"injury_dice"))


func test_a_zero_or_missing_value_is_refused() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(Weapon.parse(&"x", {"name": "X", "category": "melee", "hands": 1, "keywords": [{"dice": 0}]}, "test", errors))
	assert_null(Weapon.parse(&"x", {"name": "X", "category": "melee", "hands": 1, "keywords": ["injury_dice"]}, "test", errors))
	assert_eq(errors.size(), 2)


func test_cover_always_in_cover_unless_ignore_cover() -> void:
	assert_null(AttackHelper.modifier(_attack(0), &"cover"), "in the open")
	state.get_model(target).keywords = [AttackHelper.keyword(&"cover")] as Array[KeywordEntry]
	assert_eq(AttackHelper.modifier(_attack(0), &"cover").dice, -1, "COVER: always in cover")
	assert_null(AttackHelper.modifier(_attack(1), &"cover"), "IGNORE COVER")


func test_grenade_only_on_grenades() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(Weapon.parse(&"x", {"name": "X", "category": "ranged", "hands": 1, "range": 6, "keywords": ["grenade"]}, "test", errors))
	assert_not_null(Weapon.parse(&"x", {"name": "X", "category": "grenade", "range": 6, "keywords": ["grenade"]}, "test", errors))


func test_shield_combo_frees_the_shields_hand() -> void:
	var catalog: ItemCatalog = state.rules.items
	var model: ModelState = state.get_model(shooter)
	var items: Array[Weapon] = [catalog.get_item(&"t_combo_gun"), catalog.get_item(&"t_shield")]
	assert_eq(Hands.error(items, model), "", "the shield takes no ranged hand beside it")
	items = [catalog.get_item(&"t_plain_gun"), catalog.get_item(&"t_shield")]
	assert_ne(Hands.error(items, model), "", "without SHIELD COMBO: three ranged hands")
	items = [catalog.get_item(&"t_polearm"), catalog.get_item(&"t_shield")]
	assert_eq(Hands.error(items, model), "", "CUMBERSOME with SHIELD COMBO and a shield")


func test_bayonet_needs_a_bayonet_lug_weapon() -> void:
	var unit: Unit = AttackHelper.unit({}, PackedStringArray(), state.rules.items)
	assert_eq(unit.loadout_error([&"t_bayonet"] as Array[StringName], state.rules.items), "T Bayonet needs a BAYONET LUG weapon.")
	assert_eq(unit.loadout_error([&"t_combo_gun", &"t_bayonet"] as Array[StringName], state.rules.items), "")


func test_an_item_gives_model_keywords() -> void:
	var unit: Unit = AttackHelper.unit({}, PackedStringArray(), state.rules.items)
	var model: ModelState = ModelState.new(-1, 0, Vector3.ZERO, 32)
	model.set_profile(unit.profile([&"t_mask"] as Array[StringName], state.rules.items))
	assert_true(model.negates(&"gas"), "a gas mask: NEGATE GAS")
	assert_true(Keywords.always_in_cover(model))


func test_a_weapon_with_a_keyword_not_implemented_is_not_used() -> void:
	var model: ModelState = state.get_model(shooter)
	model.weapons = [&"t_blast", &"t_gun"] as Array[StringName]
	assert_eq(model.weapon_slots(state.rules.items, Weapon.Kind.RANGED), [1] as Array[int])
	assert_eq(state.rules.items.get_item(&"t_blast").unusable_reason(), "T Blast cannot be used yet: BLAST (2\") not implemented.")
