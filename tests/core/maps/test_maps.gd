extends GutTest
## Brief 016: placed kit pieces, the map format and the map editor's Check.

const OLD_TABLE: String = "res://tests/fixtures/no_mans_land_table_before_016.json"


func _kit(blocks: Array) -> KitPiece:
	var errors: PackedStringArray = PackedStringArray()
	var kit: KitPiece = KitPiece.parse(&"test_kit", {"id": "test_kit", "name": "Test kit", "blocks": blocks}, "test", errors)
	assert_eq(errors, PackedStringArray())
	return kit


func test_a_placed_pieces_blocks_move_turn_and_scale_with_it() -> void:
	var kit: KitPiece = _kit([{"center": [2, 0], "size": [1, 3, 0.5], "base": 1, "turn": 15, "shape": "ramp", "tag": "ladder"}])
	var placed: Dictionary = kit.placed_blocks(Vector3(10, 0.5, 20), 90.0, Vector3.ONE * 2.0)[0]
	# Turned 90°, the piece's own +x points to world -z (Node3D.rotation.y).
	assert_almost_eq(float(placed["center"][0]), 10.0, 0.0001)
	assert_almost_eq(float(placed["center"][1]), 16.0, 0.0001, "2\" along own x, doubled, turned to -z")
	assert_eq(placed["size"], [2.0, 6.0, 1.0], "scaled")
	assert_almost_eq(float(placed["base"]), 2.5, 0.0001, "the floor it stands on plus its own base, scaled")
	assert_almost_eq(float(placed["turn"]), 105.0, 0.0001, "the block's own turn plus the piece's")
	assert_eq(placed["shape"], "ramp")
	assert_eq(placed["tag"], "ladder")
	var piece: TerrainPiece = MapBlock.piece_of(placed)
	assert_true(piece.local_x_axis().is_equal_approx(Vector2(cos(deg_to_rad(105.0)), -sin(deg_to_rad(105.0)))))


func test_a_map_round_trips() -> void:
	var data: Dictionary = {
		"format": 1, "name": "Round trip", "table": {"width": 36, "depth": 24}, "ground": "plain",
		"pieces": [{"kit": "sandbag_wall", "at": [6, 0, 6], "turn": 45, "scale": 1.5, "name": "Bags"}],
		"blocks": [{"name": "Hill", "group": "hill", "center": [20, 12], "size": [4, 1, 3], "turn": 30, "shape": "ramp", "blocks_sight": false, "cover_max_base_mm": 40}],
		"notes": "A test.",
	}
	var errors: PackedStringArray = PackedStringArray()
	var map: GameMap = GameMap.parse(&"round_trip", data, "test", errors)
	assert_eq(errors, PackedStringArray())
	var again: Dictionary = GameMap.parse(&"round_trip", JSON.parse_string(JSON.stringify(map.to_data())), "again", errors).to_data()
	assert_eq(errors, PackedStringArray())
	assert_eq(JSON.stringify(again), JSON.stringify(map.to_data()))
	assert_eq(map.terrain_count(), map.kits[&"sandbag_wall"].blocks.size() + 1)
	assert_eq(GameMap.parse(&"bad", {"table": {"width": 48, "depth": 48}, "pieces": [{"kit": "../x"}]}, "bad", errors), null)
	assert_true(", ".join(errors).contains("kit piece id"), "a path is never a kit id")


func test_the_converted_claim_map_gives_the_same_rules_terrain() -> void:
	var before: GameState = GameState.new(1)
	for command: Command in TableSetup.commands(TableSetup.load_file(OLD_TABLE), false):
		assert_eq(before.execute(command), "")
	var match_state: GameState = MatchHelper.start(MatchHelper.CLAIM, MatchHelper.warband(["drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	assert_eq(match_state.terrain.size(), before.terrain.size())
	for i: int in before.terrain.size():
		var a: TerrainPiece = before.terrain[i]
		var b: TerrainPiece = match_state.terrain[i]
		assert_eq([a.id, a.shape, a.footprint_center, a.footprint_size, a.rotation, a.base_height, a.height, a.tag, a.blocks_sight, a.cover_max_base_mm],
			[b.id, b.shape, b.footprint_center, b.footprint_size, b.rotation, b.base_height, b.height, b.tag, b.blocks_sight, b.cover_max_base_mm], "piece %d" % i)
	# The objectives are the same pieces the scenario named before brief 016.
	var old: Array = TableSetup.load_file(OLD_TABLE)["terrain"]
	var prefixes: Array = [["chapel"], ["graveyard", "headstone"], ["crater rim"], ["barricade"], ["farmhouse"]]
	for k: int in prefixes.size():
		var expected: PackedInt32Array = PackedInt32Array()
		for i: int in old.size():
			for prefix: String in prefixes[k]:
				if String(old[i]["name"]).begins_with(prefix):
					expected.append(before.terrain[i].id)
		assert_eq(match_state.match_state.objective_pieces[k], expected, match_state.match_state.scenario.objectives[k].name)


func test_check_finds_an_overlap_and_an_uncovered_objective() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var map: GameMap = GameMap.parse(&"check", {"table": {"width": 48, "depth": 48}, "blocks": [
		{"name": "Wall", "center": [24, 24], "size": [4, 2, 1]},
		{"name": "Crate", "center": [25.5, 24], "size": [2, 1, 2]},
		{"name": "Touching", "center": [27.5, 24], "size": [2, 1, 2]},
	]}, "test", errors)
	assert_eq(errors, PackedStringArray())
	var problems: PackedStringArray = MapCheck.problems(map, [MatchHelper.scenario(MatchHelper.CLAIM)] as Array[Scenario])
	var text: String = "\n".join(problems)
	assert_true(text.contains("Wall and Crate overlap"), text)
	assert_false(text.contains("Touching overlap") or text.contains("and Touching overlap"), "touching is not overlapping")
	assert_false(text.contains("\"Ruined chapel\""), "the wall covers the centre objective")
	assert_true(text.contains("objective \"Graveyard\" at (18, 6) has no terrain on it"), text)


# Brief 017: per-axis scale, a visual tilt, sunk pieces and auto collision.

func test_a_tilted_unevenly_scaled_piece_gets_the_upright_box_around_its_block() -> void:
	var kit: KitPiece = _kit([{"center": [0, 0], "size": [2, 1, 1]}])
	# Scaled (1, 3, 2), then tipped 90° about x: own y becomes world +z, own z world -y.
	var placed: Dictionary = kit.placed_blocks(Vector3(10, 2, 20), 0.0, Vector3(1, 3, 2), Vector2(90, 0))[0]
	assert_eq(placed["size"], [2.0, 2.0, 3.0])
	assert_almost_eq(float(placed["base"]), 1.0, 0.0001)
	assert_almost_eq(float(placed["center"][1]), 21.5, 0.0001, "3\" deep, reaching from the origin towards +z")
	# Sunk 0.5" into the table: cut at the tabletop.
	var sunk: Dictionary = kit.placed_blocks(Vector3(10, -0.5, 20), 0.0)[0]
	assert_eq([sunk["base"], sunk["size"][1]], [0.0, 0.5])


func test_a_map_keeps_per_axis_scale_and_tilt_and_check_lists_auto_collision_once() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var map: GameMap = GameMap.parse(&"tts", {"table": {"width": 48, "depth": 48}, "pieces": [
		{"kit": "sandbag_wall", "at": [10, 0, 10], "scale": [1, 2, 0.5], "tilt": [10, 0]},
	]}, "test", errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(map.to_data()["pieces"][0]["scale"], [1.0, 2.0, 0.5])
	assert_eq(map.to_data()["pieces"][0]["tilt"], [10.0, 0.0])
	var rough: KitPiece = _kit([{"center": [0, 0], "size": [4, 2, 4], "auto": true}])
	map.kits[rough.id] = rough
	for x: float in [20.0, 22.0]:
		var placement: GameMap.Placement = GameMap.Placement.new()
		placement.kit = rough.id
		placement.at = Vector3(x, 0, 30)
		map.pieces.append(placement)
	var text: String = "\n".join(MapCheck.problems(map))
	assert_eq(text.count("Auto collision: kit piece 'test_kit'"), 1, text)
	assert_false(text.contains("overlap"), "auto boxes overlapping each other are not listed")
