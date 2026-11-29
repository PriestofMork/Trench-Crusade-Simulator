extends GutTest
## The abilities of brief 013 (ruling 7), one short test each, on models
## given the ability directly (invented items and units only).

const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"t_rifle", {"name": "T Rifle", "tags": ["RANGED(24)", "2-HANDED", "Bull's Eye", "Tungsten-Orichalcum Alloy Shot"]}),
		AttackHelper.weapon(&"t_auto", {"name": "T Auto", "tags": ["RANGED(24)", "2-HANDED", "AUTOMATIC(2)", "Focused Fire"]}),
		AttackHelper.weapon(&"t_hammer", {"name": "T Hammer", "tags": ["MELEE", "2-HANDED", "HEAVY"]}),
		AttackHelper.weapon(&"t_plate", {"name": "T Plate", "tags": ["ARMOUR(2)"]}),
		AttackHelper.weapon(&"t_machine", {"name": "T Machine", "tags": ["ARMOUR(3)", "Steadfast", "Bulky"]}),
		AttackHelper.weapon(&"trench_shield", {"name": "Trench Shield", "tags": ["SHIELD", "ARMOUR(1)", "HELD"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"t_rifle", &"hook_blade"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName])


func _give(model_id: int, ids: Array[StringName]) -> ModelState:
	var model: ModelState = state.get_model(model_id)
	for id: StringName in ids:
		model.abilities.append(AbilityRegistry.standard().get_ability(id))
	return model


func _friend(pos: Vector3) -> int:
	return AttackHelper.place(state, 0, pos, [&"hook_blade"] as Array[StringName])


func _attack_mods() -> Array[RollModifier]:
	return RollPipeline.modifiers_for(state, Attacks.attack_request(state, state.get_model(a), state.get_model(b), 0, Attacks.RANGED))


func _injury_mods(weapon: StringName, critical: bool = false, kind: StringName = Attacks.RANGED) -> Array[RollModifier]:
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.weapon_id = weapon
	request.context = {Attacks.ATTACK_KIND: kind, Attacks.CRITICAL: critical}
	return RollPipeline.modifiers_for(state, request)


func _success_mods(actor: int, action: StringName, context: Dictionary = {}) -> Array[RollModifier]:
	var request: RollRequest = RollRequest.success(state.get_model(actor).player, actor, action, true, "test")
	request.context = context
	return RollPipeline.modifiers_for(state, request)


func test_absolute_faith_no_blood_spent_against_its_shots() -> void:
	state.get_model(a).set_markers(Markers.BLOOD, 2)
	var blood: RollChoiceProvider = null
	for provider: RollChoiceProvider in state.rules.choice_providers:
		if provider.id == &"blood":
			blood = provider
	var request: RollRequest = Attacks.attack_request(state, state.get_model(a), state.get_model(b), 0, Attacks.RANGED)
	assert_not_null(blood.offer(state, request), "offered without the ability")
	_give(a, [&"absolute_faith"])
	assert_null(blood.offer(state, request))


func test_onward_christian_soldiers_negates_fear_within_8() -> void:
	var cleric: int = _friend(Vector3(10, 0, 16))
	_give(cleric, [&"onward_christian_soldiers"])
	var attacker: ModelState = state.get_model(a)
	attacker.unit = AttackHelper.unit({"tags": ["NEW ANTIOCH"]})
	assert_true(Abilities.negates(state, attacker, &"fear"))
	state.get_model(cleric).position = Vector3(10, 0, 30)
	assert_false(Abilities.negates(state, attacker, &"fear"), "more than 8\" away")


func test_god_is_with_us_gives_a_blessing_marker() -> void:
	var friend: int = _friend(Vector3(10, 0, 14))
	_give(a, [&"god_is_with_us"])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, GodIsWithUsAbility.ACTION)), "")
	AttackHelper.spend_nothing(state)
	assert_eq(state.pending.kind, PendingDecision.Kind.OPTION_CHOICE, "itself or the friend")
	assert_eq(state.pending.options.size(), 2)
	assert_eq(state.execute(ChooseOptionCommand.new(0, state.pending.options.find(Vector2i(friend, 0)))), "")
	assert_eq(state.get_model(friend).marker_count(Markers.BLESSING), 1)
	assert_eq(state.get_model(a).marker_count(Markers.BLESSING), 0)


func test_option_choice_runs_the_ability_whose_action_was_taken() -> void:
	# Treat offers (friend, 0) too; God is With Us! must still be the one used.
	var friend: int = _friend(Vector3(10, 0, 11.8))
	state.get_model(friend).set_markers(Markers.BLOOD, 1)
	_give(a, [&"god_is_with_us", &"treat"])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, GodIsWithUsAbility.ACTION)), "")
	AttackHelper.spend_nothing(state)
	assert_eq(state.execute(ChooseOptionCommand.new(0, state.pending.options.find(Vector2i(friend, 0)))), "")
	assert_eq(state.get_model(friend).marker_count(Markers.BLESSING), 1)
	assert_eq(state.get_model(friend).marker_count(Markers.BLOOD), 1, "not treated")


func test_shock_charge_one_more_die_on_the_charge_bonus() -> void:
	_give(a, [&"shock_charge"])
	var request: RollRequest = RollRequest.d6(0, a, b, &"charge", "Charge")
	request.context = {ChargeExecution.CHARGE_BONUS: true}
	assert_eq(AttackHelper.modifier(RollPipeline.modifiers_for(state, request), &"shock_charge").dice, 1, "2D6, keep the highest")


func test_assault_drill_keeps_the_charge_bonus_with_a_heavy_melee_weapon() -> void:
	var model: ModelState = state.get_model(a)
	model.weapons = [&"t_hammer"] as Array[StringName]
	assert_false(Keywords.allows_charge_bonus(state, model))
	_give(a, [&"assault_drill"])
	assert_true(Keywords.allows_charge_bonus(state, model))


func test_finish_the_fallen_against_down_targets_only() -> void:
	_give(a, [&"finish_the_fallen"])
	assert_null(AttackHelper.modifier(_injury_mods(&"hook_blade", false, Attacks.MELEE), &"finish_the_fallen"))
	state.get_model(b).down = true
	assert_eq(AttackHelper.modifier(_injury_mods(&"hook_blade", false, Attacks.MELEE), &"finish_the_fallen").dice, 1)
	state.get_model(b).keywords = [AttackHelper.keyword(&"demonic")] as Array[KeywordEntry]
	assert_null(AttackHelper.modifier(_injury_mods(&"hook_blade", false, Attacks.MELEE), &"finish_the_fallen"), "not DEMONIC")


func test_treat_removes_a_blood_marker_with_expert_medic_dice() -> void:
	_give(a, [&"treat"])
	TurnHelper.ready_to_act(state, a)
	assert_ne(BeginActionCommand.unavailable_reason(state, state.get_model(a), TreatAbility.ACTION), "", "nothing to treat")
	var friend: int = _friend(Vector3(10, 0, 11.8))
	state.get_model(friend).set_markers(Markers.BLOOD, 2)
	assert_null(AttackHelper.modifier(_success_mods(a, TreatAbility.ACTION), &"expert_medic"))
	_give(a, [&"expert_medic"])
	assert_eq(AttackHelper.modifier(_success_mods(a, TreatAbility.ACTION), &"expert_medic").dice, 2)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, TreatAbility.ACTION)), "")
	AttackHelper.spend_nothing(state)
	assert_eq(state.get_model(friend).marker_count(Markers.BLOOD), 1, "the one option, taken at once")


func test_treat_stands_up_a_down_friend() -> void:
	_give(a, [&"treat"])
	var friend: int = _friend(Vector3(10, 0, 11.8))
	state.get_model(friend).down = true
	assert_eq(TreatAbility.new().options_for(state, state.get_model(a)), [Vector2i(friend, TreatAbility.STAND_UP)] as Array[Vector2i])


func test_ropes_and_pitons_on_climb_rolls() -> void:
	_give(a, [&"ropes_and_pitons"])
	assert_eq(AttackHelper.modifier(_success_mods(a, &"move", {MoveExecution.MOVE_ROLL: &"climb"}), &"ropes_and_pitons").dice, 1)
	assert_null(AttackHelper.modifier(_success_mods(a, &"move", {MoveExecution.MOVE_ROLL: &"jump"}), &"ropes_and_pitons"))


func test_fanfare_dash_rolls_of_friends_within_4() -> void:
	var friend: int = _friend(Vector3(10, 0, 14))
	_give(a, [&"fanfare"])
	assert_eq(AttackHelper.modifier(_success_mods(friend, &"dash"), &"fanfare").dice, 1)
	state.get_model(friend).position = Vector3(10, 0, 20)
	assert_null(AttackHelper.modifier(_success_mods(friend, &"dash"), &"fanfare"))


func test_inured_to_pain_minus_one_injury_die_against_it() -> void:
	_give(b, [&"inured_to_pain"])
	assert_eq(AttackHelper.modifier(_injury_mods(&"t_rifle"), &"inured_to_pain").dice, -1)


func test_bulls_eye_ignores_armour_on_a_critical() -> void:
	_give(a, [&"bulls_eye"])
	state.get_model(b).equipment = [&"t_plate"] as Array[StringName]
	assert_null(AttackHelper.modifier(_injury_mods(&"t_rifle"), &"bulls_eye"))
	var total: int = 0
	for modifier: RollModifier in _injury_mods(&"t_rifle", true):
		total += modifier.total
	assert_eq(total, 0, "Armour 2 counts as 0")
	assert_null(AttackHelper.modifier(_injury_mods(&"hook_blade", true), &"bulls_eye"), "only with its own weapon")


func test_alloy_shot_at_short_range_only() -> void:
	_give(a, [&"alloy_shot"])
	assert_eq(AttackHelper.modifier(_injury_mods(&"t_rifle"), &"alloy_shot").dice, 1)
	state.get_model(b).position = Vector3(30, 0, 10)
	assert_null(AttackHelper.modifier(_injury_mods(&"t_rifle"), &"alloy_shot"), "long range")


func test_focused_fire_keeps_the_first_target() -> void:
	var c: int = AttackHelper.place(state, 1, Vector3(16, 0, 13), [&"hook_blade"] as Array[StringName])
	state.get_model(a).weapons = [&"t_auto"] as Array[StringName]
	_give(a, [&"focused_fire"])
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b))
	assert_eq(result.error, "")
	AttackHelper.spend_nothing(state)
	assert_null(state.pending, "no choice: c is not offered")
	assert_ne(c, -1)


func test_steadfast_down_becomes_a_minor_hit() -> void:
	_give(b, [&"steadfast"])
	TurnHelper.ready_to_act(state, a)
	# Hit (6, 6 is a critical: no), injury 4 + 3 = 7: Down, made a minor hit.
	state.dice = AttackHelper.LoadedDice.new([5, 4, 4, 3])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	AttackHelper.spend_nothing(state)
	var target: ModelState = state.get_model(b)
	assert_false(target.down)
	assert_eq(target.marker_count(Markers.BLOOD), 1)


func test_bulky_base_charge_die_and_no_trench_shield() -> void:
	var unit: Unit = AttackHelper.unit({"base": 32}, PackedStringArray(), state.rules.items)
	assert_eq(unit.base_for([&"t_machine"] as Array[StringName], state.rules.items), 40)
	assert_ne(unit.loadout_error([&"t_machine", &"trench_shield"] as Array[StringName], state.rules.items), "")
	assert_eq(unit.loadout_error([&"t_machine"] as Array[StringName], state.rules.items), "")
	_give(a, [&"bulky"])
	assert_eq(Abilities.charge_bonus_sides(state.get_model(a)), 3)


func test_kit_options_one_must_be_carried() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var unit: Unit = AttackHelper.unit({"kit_options": [{"items": ["t_plate"]}, {"items": ["t_machine"], "cost": 10}],
		"equipment_rules": [{"rule": "no_category", "categories": ["armour"]}]}, errors, state.rules.items)
	assert_eq(errors, PackedStringArray())
	assert_ne(unit.loadout_error([] as Array[StringName], state.rules.items), "", "one of them")
	assert_eq(unit.loadout_error([&"t_machine"] as Array[StringName], state.rules.items), "", "fixed kit passes the armour rule")
	assert_ne(unit.loadout_error([&"t_plate", &"t_machine"] as Array[StringName], state.rules.items), "", "not both")


func test_a_faction_checks_its_armoury_and_limits() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var faction: Faction = Faction.parse(&"t", {"name": "T", "units": {"drill_trooper": {"max": 2}},
		"items": {"bolt_carbine": {"limit": 1}, "hook_blade": {}}}, "test", errors)
	var entries: Array = []
	for i: int in 2:
		var entry: Warband.Entry = Warband.Entry.new()
		entry.unit_id = &"drill_trooper"
		entry.items = [&"bolt_carbine", &"hook_blade"] as Array[StringName]
		entries.append(entry)
	assert_true(faction.warband_error(entries, UnitCatalog.standard(), ItemCatalog.standard()).contains("at most 1"))
	(entries[1] as Warband.Entry).items = [&"hook_blade"] as Array[StringName]
	assert_eq(faction.warband_error(entries, UnitCatalog.standard(), ItemCatalog.standard()), "")
	(entries[1] as Warband.Entry).items = [&"rivet_gun"] as Array[StringName]
	assert_true(faction.warband_error(entries, UnitCatalog.standard(), ItemCatalog.standard()).contains("armoury"))
