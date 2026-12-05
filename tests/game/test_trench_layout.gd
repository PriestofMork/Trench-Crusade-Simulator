extends GutTest
## Drawn trench walls (brief 021b): the same every time, near the rules' edge,
## and split where the style changes.


func _sheet(style_b: Ground.Style = Ground.Style.MUD) -> GroundSheet:
	var sheet: GroundSheet = GroundSheet.new(24.0, 24.0)
	sheet.brush = GroundSheet.Brush.TRENCH
	for stroke: Array in [[Ground.Style.BOARD, Vector2(3, 10), Vector2(12, 12)], [style_b, Vector2(12, 12), Vector2(20, 9)]]:
		sheet.style = stroke[0]
		sheet.begin(stroke[1])
		sheet.drag_to(stroke[2])
		sheet.end()
	return sheet


func _ground() -> Ground:
	var sheet: GroundSheet = _sheet()
	return Ground.make(24.0, 24.0, sheet.ground.heights, sheet.ground.marks)


func _told(layout: TrenchLayout, square: Vector2i = Vector2i(-1, -1)) -> Array:
	var told: Array = []
	for run: TrenchLayout.Run in layout.runs:
		if square.x < 0 or run.square == square:
			told.append([run.board, run.square, run.points, run.out, run.tops, run.starts, run.ends])
	for plank: TrenchLayout.Plank in layout.planks:
		if square.x < 0 or plank.square == square:
			told.append([plank.at, plank.along, plank.length])
	told.sort_custom(func(a: Array, b: Array) -> bool: return str(a) < str(b))
	return told


func test_the_same_map_gives_the_same_layout() -> void:
	var first: TrenchLayout = TrenchLayout.make(_ground(), 5)
	assert_gt(first.runs.size(), 4)
	assert_gt(first.planks.size(), 20)
	assert_eq(str(_told(first)), str(_told(TrenchLayout.make(_ground(), 5))))
	assert_ne(str(_told(first)), str(_told(TrenchLayout.make(_ground(), 6))), "another seed, another look")
	# One square worked out on its own (while painting) has the same walls.
	var alone: TrenchLayout = TrenchLayout.make(_ground(), 5, false, Rect2i(1, 1, 1, 1))
	var whole: TrenchLayout = TrenchLayout.make(_ground(), 5, false)
	assert_eq(str(_told(alone, Vector2i(1, 1))), str(_told(whole, Vector2i(1, 1))))


func test_walls_stay_near_the_rules_edge() -> void:
	var ground: Ground = _ground()
	var worst: float = 0.0
	for run: TrenchLayout.Run in TrenchLayout.make(ground, 5, false).runs:
		for i: int in run.points.size() - 1:
			for k: int in 5:
				var p: Vector2 = run.points[i].lerp(run.points[i + 1], k / 4.0)
				var nearest: float = INF
				for wall: Ground.Wall in ground.walls:
					nearest = minf(nearest, p.distance_to(wall.a.lerp(wall.b, wall.along(p))))
				worst = maxf(worst, nearest)
	assert_lt(worst, TrenchLayout.MAX_SHIFT)


func test_a_run_ends_where_the_style_changes() -> void:
	var joints: int = 0
	for run: TrenchLayout.Run in TrenchLayout.make(_ground(), 5).runs:
		for end: int in 2:
			if (run.starts if end == 0 else run.ends) == (TrenchLayout.Join.MUD if run.board else TrenchLayout.Join.BOARD):
				joints += 1
				assert_almost_eq(run.points[0 if end == 0 else run.points.size() - 1].x, 12.0, 1.8)
	assert_eq(joints, 4, "one change on each side, seen from both runs")


func test_planks_can_be_taken_off() -> void:
	var sheet: GroundSheet = _sheet()
	var before: int = TrenchLayout.make(sheet.ground, 1).planks.size()
	sheet.brush = GroundSheet.Brush.NO_DUCKBOARD
	sheet.radius = 1.5
	sheet.begin(Vector2(8, 11))
	assert_not_null(sheet.end())
	assert_lt(TrenchLayout.make(sheet.ground, 1).planks.size(), before)
	assert_eq(TrenchLayout.make(sheet.ground, 1, false).planks.size(), 0)


func test_a_wide_floor_gets_a_deck_and_hand_runs_are_laid() -> void:
	var sheet: GroundSheet = _sheet()
	sheet.brush = GroundSheet.Brush.TRENCH
	sheet.trench_width = 6.0
	sheet.begin(Vector2(12, 19))
	sheet.end()
	var layout: TrenchLayout = TrenchLayout.make(sheet.ground, 1)
	var deck: int = 0
	for plank: TrenchLayout.Plank in layout.planks:
		if Vector2(plank.at.x, plank.at.z).distance_to(Vector2(12, 19)) < 2.6:
			deck += 1
			assert_lt(plank.length, TrenchLayout.PANEL_WIDTH + 0.01)
	assert_gt(deck, 12, "the crater is decked")
	assert_true(TrenchLayout.make(_ground(), 1)._deck.is_empty(), "narrow trenches keep the middle line")
	# A hand run on open ground, and one across the trench: the automatic boards make room.
	var before: int = layout.planks.size()
	var runs: Array[PackedVector2Array] = [PackedVector2Array([Vector2(2, 2), Vector2(8, 2)]), PackedVector2Array([Vector2(7, 8), Vector2(7, 14)])]
	var with_runs: TrenchLayout = TrenchLayout.make(sheet.ground, 1, true, Rect2i(0, 0, 10000, 10000), runs)
	assert_lt(with_runs.planks.size() - before, 18 + 18, "the boards under the second run made room")
	assert_gt(with_runs.planks.size() - before, 18)


func test_hand_runs_go_through_the_map_file() -> void:
	var sheet: GroundSheet = _sheet()
	var shape: Dictionary = sheet.to_data()
	shape.erase("base")
	var data: Dictionary = {"format": GameMap.FORMAT, "name": "x", "table": {"width": 24, "depth": 24}, "ground": "plain", "pieces": [], "blocks": [], "shape": shape, "trench": {"seed": 3}}
	var errors: PackedStringArray = PackedStringArray()
	assert_eq(GameMap.parse(&"x", data, "x", errors).duckboard_runs.size(), 0, "a map without runs loads as before")
	data["trench"]["runs"] = [[[1.0, 2.0], [3.5, 4.25], [6.0, 4.0]]]
	var map: GameMap = GameMap.parse(&"x", JSON.parse_string(JSON.stringify(data)), "x", errors)
	assert_eq(errors.size(), 0)
	assert_eq(map.duckboard_runs, [PackedVector2Array([Vector2(1, 2), Vector2(3.5, 4.25), Vector2(6, 4)])])
	assert_eq(map.to_data()["trench"]["runs"], data["trench"]["runs"])
	data["trench"]["runs"] = [[[1, 2]]]
	assert_null(GameMap.parse(&"x", data, "x", errors), "a run needs two points")
