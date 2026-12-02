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
