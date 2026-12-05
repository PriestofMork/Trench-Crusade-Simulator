extends GutTest
## Brief 023: New Antioch's special rules, one short test each (invented
## items and units only).

const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"t_knife", {"name": "T Knife", "tags": ["MELEE", "1-HANDED", "Despatch"]}),
		AttackHelper.weapon(&"satchel_charge", {"name": "T Satchel", "tags": ["GRENADE", "RANGED(8)", "HEAVY"]}),
		AttackHelper.weapon(&"t_shrine", {"name": "T Shrine", "tags": ["EQUIPMENT", "DEPLOYABLE", "Site of Worship"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10))
	b = AttackHelper.place(state, 1, Vector3(10, 0, 30))


func _give(model_id: int, id: StringName) -> ModelState:
	var model: ModelState = state.get_model(model_id)
	model.abilities.append(AbilityRegistry.standard().get_ability(id))
	return model


## A 2" by 2" piece whose west face is at x = 18 (beside a model at (17.36, 0, 10)).
func _mined_piece() -> TerrainPiece:
	var piece: TerrainPiece = AttackHelper.piece(state, Vector2(19, 10), Vector3(2, 1, 2))
	state.mines[piece.id] = b
	state.get_model(a).position = Vector3(13, 0, 10)
	return piece


func _move_into_mine() -> CommandResult:
	return state.submit(TurnHelper.move(state, a, [Vector3(17.36, 0, 10)] as Array[Vector3]))


func test_a_fireteam_activates_and_ends_together() -> void:
	var partner: int = AttackHelper.place(state, 0, Vector3(14, 0, 10))
	state.fireteams = [Vector2i(a, partner)] as Array[Vector2i]
	TurnHelper.grant_move(state, a)
	assert_true(state.turn.in_activation(partner), "the partner joins")
	assert_eq(state.execute(EndActivationCommand.new(0, a)), "")
	assert_true(state.turn.has_activated(a))
	assert_true(state.turn.has_activated(partner), "ending one ends both")


func test_concentrated_attack_bloodbath_for_3_after_the_partner_hit() -> void:
	var partner: int = AttackHelper.place(state, 0, Vector3(14, 0, 10))
	state.turn.team_ids = [a, partner] as Array[int]
	assert_false(Fireteams.record_hit(state, partner, b))
	assert_true(Fireteams.record_hit(state, a, b), "the partner hit it earlier")
	var blood: MarkerSpendChoice = null
	for provider: RollChoiceProvider in state.rules.choice_providers:
		if provider is MarkerSpendChoice and (provider as MarkerSpendChoice).bloodbath.size() > 0:
			blood = provider
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.context = {Attacks.ATTACK_KIND: Attacks.MELEE}
	assert_eq(blood.bloodbath_cost(request, state.get_model(b)), 6)
	request.context[Attacks.CONCENTRATED] = true
	assert_eq(blood.bloodbath_cost(request, state.get_model(b)), 3)


func test_hold_your_fire_forces_the_next_activation() -> void:
	var other: int = AttackHelper.place(state, 1, Vector3(30, 0, 30))
	_give(a, &"hold_your_fire")
	TurnHelper.ready_to_act(state, a)
	assert_eq(state.execute(BeginActionCommand.new(0, a, HoldYourFireAbility.ACTION, b)), "")
	assert_true(state.turn.has_activated(a), "the Lieutenant's activation ends")
	assert_ne(TurnFlow.activation_error(state, 1, state.get_model(other)), "", "another model is refused")
	assert_eq(TurnFlow.activation_error(state, 1, state.get_model(b)), "")


func test_trench_mole_count_limit() -> void:
	var mole: TrenchMoleAbility = AbilityRegistry.standard().get_ability(&"trench_mole")
	assert_eq(mole.upgrade_limit(999), 2)
	assert_eq(mole.upgrade_limit(1000), 3)
	assert_eq(mole.upgrade_keywords()[0].id(), &"infiltrator")


func test_set_mine_marks_the_piece_it_touches() -> void:
	var piece: TerrainPiece = AttackHelper.piece(state, Vector2(19, 10), Vector3(2, 1, 2))
	state.get_model(a).position = Vector3(17.36, 0, 10)
	_give(a, &"set_mine")
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, SetMineAbility.ACTION)), "")
	AttackHelper.spend_nothing(state)
	assert_true(Mines.is_mined(state, piece.id))


func test_moving_into_a_mine_stops_injures_and_clears_it() -> void:
	var piece: TerrainPiece = _mined_piece()
	TurnHelper.grant_move(state, a)
	state.dice = AttackHelper.LoadedDice.new([1, 1])
	var result: CommandResult = _move_into_mine()
	assert_eq(result.error, "")
	AttackHelper.spend_nothing(state)
	assert_eq(AttackHelper.of_kind(result.events, E.MINE_DETONATED).size(), 1)
	assert_false(Mines.is_mined(state, piece.id))
	assert_almost_eq(state.get_model(a).position.x, 17.36, 0.15, "stopped at contact")


func test_negate_mined_passes_the_mine() -> void:
	var piece: TerrainPiece = _mined_piece()
	state.get_model(a).keywords = [AttackHelper.keyword(&"negate", [&"mined"] as Array[StringName])] as Array[KeywordEntry]
	TurnHelper.grant_move(state, a)
	var result: CommandResult = _move_into_mine()
	assert_eq(AttackHelper.of_kind(result.events, E.MINE_DETONATED).size(), 0)
	assert_true(Mines.is_mined(state, piece.id))


func test_a_failed_defuse_sets_the_mine_off() -> void:
	var piece: TerrainPiece = _mined_piece()
	_give(a, &"defuse_mine")
	TurnHelper.grant_move(state, a)
	_move_into_mine()
	assert_eq(state.pending.kind, PendingDecision.Kind.OPTION_CHOICE, "defuse the mine?")
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1])
	var result: CommandResult = state.submit(ChooseOptionCommand.new(0, state.pending.options.find(Vector2i(piece.id, Mines.DEFUSE))))
	assert_eq(result.error, "")
	var events: Array[GameEvent] = result.events
	events.append_array(AttackHelper.spend_nothing(state))
	assert_eq(AttackHelper.of_kind(events, E.MINE_DETONATED).size(), 1)
	assert_false(Mines.is_mined(state, piece.id))


func test_fortify_and_dug_in_cover_ends_when_it_moves() -> void:
	var model: ModelState = state.get_model(a)
	var events: Array[GameEvent] = []
	CoverUntilMoved.give(model, &"fortify", "Fortify", events)
	assert_true(Keywords.always_in_cover(model))
	assert_eq(state.execute(TurnHelper.move(state, a, [Vector3(12, 0, 10)] as Array[Vector3])), "")
	assert_false(Keywords.always_in_cover(model), "it moved")


func test_despatch_ignores_armour_against_a_down_target() -> void:
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.weapon_id = &"t_knife"
	var despatch: Ability = AbilityRegistry.standard().get_ability(&"despatch")
	assert_eq(despatch.armour_after(state, request, state.get_model(b), 2), 2)
	state.get_model(b).down = true
	assert_eq(despatch.armour_after(state, request, state.get_model(b), 2), 0)


func test_ballistic_box_armour_minus_one_die_against_shrapnel() -> void:
	_give(b, &"ballistic_box_armour")
	var request: RollRequest = RollRequest.injury(0, a, b)
	request.context = {Mines.SHRAPNEL: true}
	assert_eq(AttackHelper.modifier(RollPipeline.modifiers_for(state, request), &"ballistic_box_armour").dice, -1)


func test_battlefield_demolition_ignores_heavy_on_the_satchel_charge() -> void:
	var model: ModelState = _give(a, &"battlefield_demolition")
	var satchel: Weapon = state.rules.items.get_item(&"satchel_charge")
	assert_true(Abilities.ignores_penalty(state, model, satchel, &"heavy"))
	assert_false(Abilities.ignores_penalty(state, model, state.rules.items.get_item(&"t_knife"), &"heavy"))


func test_survey_the_land_refuses_an_infiltrator_inside_16() -> void:
	var holder: ModelState = _give(b, &"survey_the_land")
	assert_ne(Abilities.late_placement_error(state, 0, Vector3(10, 0, 20), 32), "")
	assert_eq(Abilities.late_placement_error(state, 0, Vector3(40, 0, 10), 32), "", "more than 16\" from model %d" % holder.id)


func test_field_shrine_morale_bonus_capped_and_a_hit_removes_it() -> void:
	var shrines: Array[ModelState] = []
	for at: Vector3 in [Vector3(11.5, 0, 10), Vector3(20, 0, 20), Vector3(24, 0, 20), Vector3(28, 0, 20)]:
		var id: int = AttackHelper.place(state, 1, at, [] as Array[StringName], 40)
		state.get_model(id).deployable = &"t_shrine"
		shrines.append(state.get_model(id))
	assert_eq(Deployables.morale_bonus(state, 1), 9, "3 each, 9 at most")
	TurnHelper.ready_to_act(state, a)
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"fight")), "")
	AttackHelper.spend_nothing(state)
	assert_false(shrines[0].on_table(), "removed by the hit")
