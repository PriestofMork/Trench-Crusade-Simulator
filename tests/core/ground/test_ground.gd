extends GutTest
## Shaped ground (brief 021) on a 24" table.

const SIZE: int = 97


## A ground from a height function of (x, z) in inches.
func _ground(height: Callable, marks: PackedByteArray = PackedByteArray()) -> Ground:
	var heights: PackedFloat32Array = PackedFloat32Array()
	for z: int in SIZE:
		for x: int in SIZE:
			heights.append(float(height.call(x * 0.25, z * 0.25)))
	return Ground.make(24.0, 24.0, heights, marks)


func _state(ground: Ground) -> GameState:
	var state: GameState = GameState.new(1, 24.0, 24.0)
	assert_eq(state.execute(SetGroundCommand.new(ground)), "")
	return state


## A trench along z at x = 12, 2.75" wide between its walls (10.625 to 13.375).
func _trench(depth: float) -> GameState:
	return _state(_ground(func(x: float, _z: float) -> float: return -depth if absf(x - 12.0) <= 1.35 else 0.0))


func _place(state: GameState, player: int, x: float, z: float = 12.0) -> ModelState:
	var command: PlaceModelCommand = PlaceModelCommand.new(player, Vector3(x, state.ground.height_at(Vector2(x, z)), z), 32, 8.0)
	assert_eq(state.execute(command), "")
	return state.get_model(command.placed_model_id)


func test_a_slope_costs_its_own_length() -> void:
	# 45 degrees up from x = 8 to x = 11.
	var state: GameState = _state(_ground(func(x: float, _z: float) -> float: return clampf(x - 8.0, 0.0, 3.0)))
	var model: ModelState = _place(state, 0, 6.0)
	var reach: ReachField = ReachField.new(state, model.id)
	assert_almost_eq(reach.cost_to(Vector3(10.0, 2.0, 12.0)), 2.0 + 2.0 * sqrt(2.0), 0.001)
	# It leans with the slope.
	var up: Vector3 = state.height_field().floor_up_at(Vector3(9.5, 1.5, 12.0), 0.63)
	assert_almost_eq(up.angle_to(Vector3.UP), PI / 4.0, 0.01)


func test_a_trench_edge_is_an_open_climb_and_a_hop_down() -> void:
	var state: GameState = _trench(2.0)
	var model: ModelState = _place(state, 0, 12.0)
	var legality: MoveLegality = MoveLegality.new(state, model)
	var low: Vector3 = Vector3(13.375 - legality.radius, -2.0, 12.0)
	var high: Vector3 = Vector3(13.38, 0.0, 12.0)
	assert_almost_eq(legality.segment_cost(low, high), 2.0 + legality.radius, 0.02)
	assert_eq(legality.last_kind, Transitions.Kind.OPEN_CLIMB)
	assert_almost_eq(legality.segment_cost(high, low), legality.radius, 0.02)
	assert_eq(legality.last_kind, Transitions.Kind.HOP_DOWN)
	assert_eq(legality.segment_cost(Vector3(12, -2, 12), Vector3(15, 0, 12)), INF, "no walking through the wall")
	# Half the base must be on the bank, and the base may not stick into the wall.
	assert_eq(legality.point_result(Vector2(13.4, 12), HeightField.TABLE), MoveLegality.Result.OK)
	assert_eq(legality.point_result(Vector2(13.2, 12), HeightField.TABLE), MoveLegality.Result.TERRAIN)
	var reach: ReachField = ReachField.new(state, model.id)
	assert_true(reach.is_reachable(Vector3(15, 0, 12)))
	assert_eq(reach.tier_at(Vector3(15, 0, 12)), 0)


func test_falling_into_a_deep_trench_is_an_injury_roll() -> void:
	var state: GameState = _trench(3.5)
	var model: ModelState = _place(state, 0, 9.0)
	var reach: ReachField = ReachField.new(state, model.id)
	var rolls: Array[Dictionary] = reach.rolls_to(Vector3(12, -3.5, 12))
	assert_eq(rolls.size(), 1)
	# Falling in lands on the trench floor, not back on the bank.
	var events: Array[GameEvent] = []
	assert_almost_eq(Falling.fall(state, model, Vector3(10.9, 0.0, 12.0), events), 3.5, 0.001)
	assert_almost_eq(model.position.y, -3.5, 0.001)
	assert_true(Falling.hurts(3.5))


func test_the_edge_of_a_deep_trench_is_a_ledge() -> void:
	var state: GameState = _trench(3.5)
	var ledge: Dictionary = state.height_field().ledge_near(Vector2(9.5, 12), HeightField.TABLE, 0.63, 1.0, 2.9)
	assert_almost_eq(float(ledge.get("drop", 0.0)), 3.5, 0.001)
	assert_true(_trench(2.0).height_field().ledge_near(Vector2(9.5, 12), HeightField.TABLE, 0.63, 1.0, 2.9).is_empty())


func test_sight_and_cover_in_a_trench() -> void:
	var state: GameState = _trench(2.5)
	var inside: ModelState = _place(state, 0, 12.6)
	var far: ModelState = _place(state, 1, 21.0)
	var edge: ModelState = _place(state, 1, 9.9, 12.0)
	var sight: Sight = state.rules.sight
	assert_false(sight.check(state, far, inside).visible, "hidden across open ground")
	assert_true(sight.check(state, edge, inside).visible, "seen from the edge")
	assert_false(Cover.in_cover(state, edge, inside), "no wall between them within 1\"")
	var shallow: GameState = _trench(1.0)
	var target: ModelState = _place(shallow, 0, 12.6)
	var attacker: ModelState = _place(shallow, 1, 21.0)
	assert_true(shallow.rules.sight.check(shallow, attacker, target).visible)
	assert_true(Cover.in_cover(shallow, attacker, target))
	assert_true(Cover.behind_obstacle(shallow, attacker, target))
	assert_false(Cover.in_cover(shallow, target, attacker), "the trench gives the model outside nothing")


func test_flat_ground_plays_like_no_ground() -> void:
	var flat: GameState = _state(_ground(func(_x: float, _z: float) -> float: return 0.0))
	var bare: GameState = GameState.new(1, 24.0, 24.0)
	for state: GameState in [flat, bare]:
		state.execute(PlaceTerrainCommand.new(Vector2(14, 12), Vector3(3, 2, 4), 0.3))
		state.execute(PlaceTerrainCommand.new(Vector2(9, 9), Vector3(4, 1.5, 2), 0.0, 0.0, TerrainPiece.Tag.NONE, TerrainPiece.Shape.RAMP))
		state.execute(PlaceModelCommand.new(0, Vector3(10, 0, 12), 32, 6.0))
	var a: ReachField = ReachField.new(flat, 1)
	var b: ReachField = ReachField.new(bare, 1)
	var worst: float = 0.0
	for k: int in b.state_count():
		var at: Vector3 = b.state_position(k)
		if b.is_state_safe(k):
			worst = maxf(worst, absf(a.cost_to(at) - b.cost_to(at)))
	assert_lt(worst, 0.1)
	assert_null(bare.ground)


func test_ground_round_trips_and_bad_data_is_refused() -> void:
	var marks: PackedByteArray = PackedByteArray()
	marks.resize(96 * 96)
	marks[500] = Ground.Style.MUD
	var ground: Ground = _ground(func(x: float, z: float) -> float: return snappedf(sin(x) - z * 0.1, 0.01), marks)
	var data: Dictionary = JSON.parse_string(JSON.stringify(ground.to_data()))
	var errors: PackedStringArray = PackedStringArray()
	var back: Ground = Ground.parse(data, 24.0, 24.0, "x", errors)
	assert_not_null(back)
	assert_true(back.same_as(Ground.parse(back.to_data(), 24.0, 24.0, "x", errors)))
	assert_eq(back.marks, marks)
	assert_eq(errors.size(), 0)
	marks[500] = 99
	var unknown: String = Marshalls.raw_to_base64(marks.compress(FileAccess.COMPRESSION_DEFLATE))
	for bad: Array in [["heights", 5], ["heights", unknown], ["size", [97, 96]], ["cell", 0.5], ["trench", unknown], ["odd", 1]]:
		var broken: Dictionary = data.duplicate()
		broken[bad[0]] = bad[1]
		assert_null(Ground.parse(broken, 24.0, 24.0, "x", errors), str(bad[0]))
	assert_null(Ground.parse(data, 48.0, 24.0, "x", errors))


func test_trench_outline_is_smooth_and_matches_the_rules() -> void:
	# A slanting trench: its outline stays near the true line and is one chain per side.
	var normal: Vector2 = Vector2.from_angle(0.4)
	var marks: PackedByteArray = PackedByteArray()
	marks.resize(96 * 96)
	marks.fill(Ground.Style.BOARD)
	var ground: Ground = _ground(func(x: float, z: float) -> float: return -2.0 if absf((Vector2(x, z) - Vector2(12, 12)).dot(normal)) <= 1.35 else 0.0, marks)
	var chains: Array[Dictionary] = ground.trench_outlines()
	assert_eq(chains.size(), 2)
	for chain: Dictionary in chains:
		assert_eq((chain["styles"] as PackedByteArray)[0], Ground.Style.BOARD)
		for p: Vector2 in chain["points"]:
			assert_lt(absf(absf((p - Vector2(12, 12)).dot(normal)) - 1.35), 0.15)


func test_a_charge_goes_into_a_trench() -> void:
	var state: GameState = _trench(2.0)
	var charger: ModelState = _place(state, 0, 8.0)
	var target: ModelState = _place(state, 1, 12.5)
	var plan: ChargePlan = ChargePlanner.new(state, charger.id).plan(target.id)
	assert_eq(plan.error, "")
	assert_true(plan.contact)
	assert_almost_eq(plan.path[plan.path.size() - 1].y, -2.0, 0.001)
