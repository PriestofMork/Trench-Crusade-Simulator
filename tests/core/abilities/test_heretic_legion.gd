extends GutTest
## Brief 024: Heretic Legion's abilities, one short test each (invented items
## and units only).

const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"t_bomb", {"name": "T Bomb", "tags": ["RANGED(36)", "1-HANDED", "BLAST(3)", "Infernal Strike", "Mighty Explosion"]}),
		AttackHelper.weapon(&"t_quiet", {"name": "T Quiet", "tags": ["RANGED(12)", "1-HANDED", "Silent"]}),
		AttackHelper.weapon(&"t_mouth", {"name": "T Mouth", "tags": ["MELEE", "1-HANDED", "RISKY"]}),
		AttackHelper.weapon(&"t_claws", {"name": "T Claws", "tags": ["MELEE", "2-HANDED", "RISKY"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10))
	b = AttackHelper.place(state, 1, Vector3(10, 0, 30))


func _give(model_id: int, id: StringName) -> ModelState:
	var model: ModelState = state.get_model(model_id)
	model.abilities.append(AbilityRegistry.standard().get_ability(id))
	return model


func _with_tags(model_id: int, tags: Array) -> ModelState:
	var model: ModelState = state.get_model(model_id)
	model.unit = AttackHelper.unit({"tags": tags})
	return model


func _wall(centre: Vector2, size: Vector3, tag: TerrainPiece.Tag = TerrainPiece.Tag.NONE) -> void:
	var command: PlaceTerrainCommand = PlaceTerrainCommand.new(centre, size, 0.0, 0.0)
	command.tag = tag
	assert_eq(state.execute(command), "")


func _mods(request: RollRequest, source: StringName) -> int:
	var found: int = 0
	for modifier: RollModifier in RollPipeline.modifiers_for(state, request):
		if modifier.source == source:
			found += 1
	return found


func test_puppet_master_moves_up_to_d6_in_a_line_and_stops_at_impassable_terrain() -> void:
	var puppet: int = AttackHelper.place(state, 1, Vector3(14, 0, 10))
	_wall(Vector2(20, 10), Vector3(2, 3, 2), TerrainPiece.Tag.IMPASSABLE)
	_give(a, &"puppet_master")
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, PuppetMasterAbility.ACTION, puppet)), "")
	AttackHelper.spend_nothing(state)
	assert_eq(state.pending.kind, PendingDecision.Kind.LINE_MOVE)
	assert_eq(state.pending.budget, 6.0, "the D6")
	assert_ne(state.execute(LineMoveCommand.new(0, Vector2(1, 0), 7.0)), "", "no more than the D6")
	assert_eq(state.execute(LineMoveCommand.new(0, Vector2(1, 0), 6.0)), "")
	var x: float = state.get_model(puppet).position.x
	assert_between(x, 18.0, 19.0 - state.get_model(puppet).base_radius_inches() + 0.01, "stopped at the piece's face")
	assert_almost_eq(state.get_model(puppet).position.z, 10.0, 0.001, "a straight line")
	assert_false(state.turn.has_activated(puppet), "its own activation is not used")


func test_hide_refuses_ranged_targets_and_ends_when_an_enemy_comes_within_1_5() -> void:
	var hidden: ModelState = state.get_model(b)
	Hiding.hide(hidden, [] as Array[GameEvent])
	var carbine: Weapon = state.rules.items.get_item(&"bolt_carbine")
	assert_ne(Attacks.target_error(state, state.get_model(a), carbine, hidden, b), "")
	var scout: int = AttackHelper.place(state, 0, Vector3(10, 0, 25))
	assert_eq(state.execute(TurnHelper.move(state, scout, [Vector3(10, 0, 27.5)] as Array[Vector3])), "")
	assert_false(hidden.hidden, "an enemy came within 1.5\"")


func test_unholy_hymns_minus_one_die_within_8_not_stacking() -> void:
	_give(b, &"unholy_hymns")
	var second: int = AttackHelper.place(state, 1, Vector3(14, 0, 30))
	_give(second, &"unholy_hymns")
	var request: RollRequest = RollRequest.success(0, a, &"aim", true, "Aim")
	assert_eq(_mods(request, &"unholy_hymns"), 0, "20\" away")
	state.get_model(a).position = Vector3(10, 0, 24)
	assert_eq(_mods(request, &"unholy_hymns"), 1, "two Choristers, one die")


func test_legionnaire_limit_and_chosen_stat() -> void:
	var unit: Unit = AttackHelper.unit({"tags": ["Heretic Legionnaire"]})
	var legion: Ability = AbilityRegistry.standard().get_ability(&"heretic_legionnaire")
	assert_eq(legion.upgrade_limit(0, 2), 2, "as many as Troopers not upgraded")
	assert_eq(unit.profile([], ItemCatalog.standard(), [HereticLegionnaireAbility.MELEE]).melee, 1)
	assert_eq(unit.profile([], ItemCatalog.standard(), [HereticLegionnaireAbility.RANGED]).ranged, 1)
	assert_ne(unit.upgrades_error([HereticLegionnaireAbility.MELEE, HereticLegionnaireAbility.RANGED]), "", "one option")


func test_assault_beast_double_attack_off_hand_and_risky_ends_it() -> void:
	var unit: Unit = AttackHelper.unit({"tags": ["Assault Beast"], "pre_equipped": ["t_mouth", "t_claws"]}, PackedStringArray(), state.rules.items)
	var command: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 28.7), 32, 6.0, unit.profile([], state.rules.items))
	assert_eq(state.execute(command), "", "the claws take no hands")
	var wolf: int = command.placed_model_id
	TurnHelper.ready_to_act(state, wolf)
	state.dice = AttackHelper.LoadedDice.new([4, 4, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, wolf, &"fight")), "")
	assert_eq(state.pending.attack_options.size(), 2, "either weapon first")
	assert_eq(state.execute(ChooseAttackCommand.new(0, 0, b)), "", "the Mouth")
	AttackHelper.spend_nothing(state)
	assert_true(state.pending.can_stop, "a second attack is a choice")
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	var result: CommandResult = state.submit(ChooseAttackCommand.new(0, 1, b))
	result.events.append_array(AttackHelper.spend_nothing(state))
	var rolls: Array[RollResult] = AttackHelper.rolls_of(result.events, RollRequest.Kind.SUCCESS)
	assert_not_null(AttackHelper.modifier(rolls[0].modifiers, &"off_hand"), "the Claws off-hand")
	assert_true(state.turn.has_activated(wolf), "RISKY: the failed roll ends it")


func test_infernal_strike_deadly_on_the_primary_target_only() -> void:
	_give(a, &"infernal_strike")
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.weapon_id = &"t_bomb"
	assert_eq(_mods(request, &"infernal_strike"), 0, "caught in the blast")
	request.context = {Attacks.PRIMARY: true}
	assert_eq(_mods(request, &"infernal_strike"), 1)


func test_mighty_explosion_blows_away_from_the_right_point_and_stops_at_a_wall() -> void:
	var attack: AttackResolution = AttackResolution.new()
	attack.attacker_id = a
	attack.point = Vector3(10, 0, 27)
	attack.primary_id = -1
	var model: ModelState = state.get_model(b)
	assert_almost_eq(MightyExplosionAbility.direction(state, attack, model).y, 1.0, 0.001, "away from the point")
	attack.primary_id = b
	attack.point = Vector3(13, 0, 30)
	assert_almost_eq(MightyExplosionAbility.direction(state, attack, model).y, 1.0, 0.001, "the target: away from the attacker")
	_wall(Vector2(10, 33), Vector3(4, 2, 2))
	var line: LineMove.Plan = LineMove.plan(state, model, Vector2(0, 1), 3.0, LineMove.Mode.BLOWN)
	assert_lt(line.end.z, 32.0 - model.base_radius_inches() + 0.01, "stops at the wall, no climbing")
	assert_gt(line.end.z, 30.5)


func test_law_of_hell_removes_the_wretched_and_leaves_it_out_of_morale() -> void:
	_give(a, &"law_of_hell")
	_with_tags(b, ["ELITE"])
	state.get_model(b).out_of_action = true
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.context = {Attacks.ATTACK_KIND: Attacks.MELEE}
	var result: RollResult = RollResult.new()
	result.request = request
	var events: Array[GameEvent] = []
	for reaction: RollReaction in state.rules.reactions:
		if reaction.id == &"law_of_hell":
			reaction.react(state, result, events)
	assert_true(state.get_model(a).removed)
	assert_false(state.get_model(a).out_of_action, "removed, not Out of Action")
	assert_eq(AttackHelper.of_kind(events, E.MODEL_REMOVED).size(), 1)
	var other: int = AttackHelper.place(state, 0, Vector3(20, 0, 10))
	assert_eq(Morale.reason(state, 0), "", "one model left, standing: %d" % other)


func test_dark_blessing_marks_the_nearest_elite_heretic() -> void:
	_give(a, &"dark_blessing")
	var near: int = AttackHelper.place(state, 0, Vector3(14, 0, 10))
	var far: int = AttackHelper.place(state, 0, Vector3(20, 0, 10))
	var plain: int = AttackHelper.place(state, 0, Vector3(12, 0, 12))
	_with_tags(near, ["HERETIC", "ELITE"])
	_with_tags(far, ["HERETIC", "ELITE"])
	_with_tags(plain, ["HERETIC"])
	TurnFlow.take_out_of_action(state, state.get_model(a), [] as Array[GameEvent])
	assert_eq(state.get_model(near).marker_count(Markers.BLESSING), 1)
	assert_eq(state.get_model(far).marker_count(Markers.BLESSING), 0)
	assert_eq(state.get_model(plain).marker_count(Markers.BLESSING), 0, "not ELITE")


func test_silent_plus_one_die_from_behind_terrain() -> void:
	_give(a, &"silent")
	var request: RollRequest = RollRequest.success(0, a, &"shoot", false, "Shoot")
	request.target_id = b
	request.weapon_id = &"t_quiet"
	request.context = {Attacks.ATTACK_KIND: Attacks.RANGED}
	assert_eq(_mods(request, &"silent"), 0, "no terrain")
	_wall(Vector2(10, 11.7), Vector3(2, 1, 2))
	assert_eq(_mods(request, &"silent"), 1)


func test_talisman_keeps_the_activation_once() -> void:
	_give(a, &"talisman")
	_give(a, &"aim")
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, AimAbility.ACTION)), "")
	AttackHelper.spend_nothing(state)
	assert_eq(state.pending.kind, PendingDecision.Kind.OPTION_CHOICE)
	assert_eq(state.execute(ChooseOptionCommand.new(0, 0)), "")
	assert_eq(state.turn.active_model_id, a, "the activation goes on")
	assert_true(state.get_model(a).spent_keywords.has(TalismanAbility.SPENT))
	assert_false(Abilities.risky_failure_saver(state, state.get_model(a)) != null, "once a game")


func test_fiery_exodus_blood_on_enemies_within_1() -> void:
	_give(a, &"fiery_exodus")
	var near: int = AttackHelper.place(state, 1, Vector3(11.5, 0, 10))
	TurnFlow.take_out_of_action(state, state.get_model(a), [] as Array[GameEvent])
	assert_eq(state.get_model(near).marker_count(Markers.BLOOD), 1)
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 0, "too far")


func test_evil_power_on_success_rolls_but_not_attacks() -> void:
	_give(a, &"evil_power")
	var aim: RollRequest = RollRequest.success(0, a, &"aim", true, "Aim")
	assert_eq(_mods(aim, &"evil_power"), 1)
	var shot: RollRequest = RollRequest.success(0, a, &"shoot", false, "Shoot")
	shot.context = {Attacks.ATTACK_KIND: Attacks.RANGED}
	assert_eq(_mods(shot, &"evil_power"), 0)


func test_harrowing_assault_allows_a_second_fight_near_another_enemy() -> void:
	var model: ModelState = _give(a, &"harrowing_assault")
	var fight: ActionDef = state.rules.action(&"fight")
	state.turn.actions_used = [&"fight"] as Array[StringName]
	state.turn.harrowing = [b, HarrowingAssaultAbility.MOVED] as Array[int]
	assert_false(Abilities.allows_repeat(state, model, fight), "no other enemy within 1\"")
	AttackHelper.place(state, 1, Vector3(11.5, 0, 10))
	assert_true(Abilities.allows_repeat(state, model, fight))
	state.turn.actions_used.append(&"fight")
	assert_false(Abilities.allows_repeat(state, model, fight), "only one more")
