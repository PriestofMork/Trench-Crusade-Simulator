extends GutTest
## The map editor's ground brushes, and Check on shaped ground (brief 021).


func _stroke(sheet: GroundSheet, brush: GroundSheet.Brush, points: Array[Vector2]) -> GroundSheet.Patch:
	sheet.brush = brush
	sheet.begin(points[0])
	for p: Vector2 in points:
		sheet.drag_to(p)
	return sheet.end()


func test_trench_ramp_erase_and_undo() -> void:
	var sheet: GroundSheet = GroundSheet.new(24.0, 24.0)
	_stroke(sheet, GroundSheet.Brush.MOUND, [Vector2(12, 12)])
	var land: PackedFloat32Array = sheet.ground.heights.duplicate()
	assert_almost_eq(sheet.ground.height_at(Vector2(12, 12)), 1.4, 0.01, "as high as its steepness allows")
	var patch: GroundSheet.Patch = _stroke(sheet, GroundSheet.Brush.TRENCH, [Vector2(4, 12), Vector2(20, 12)])
	assert_almost_eq(sheet.ground.height_at(Vector2(6, 12)), -2.0, 0.001)
	assert_almost_eq(sheet.ground.height_at(Vector2(12, 12)), -0.6, 0.011)
	assert_eq(sheet.ground.marks[48 * 96 + 24], Ground.Style.BOARD)
	sheet.put(patch, 0)
	assert_eq(sheet.ground.heights, land)
	sheet.put(patch, 1)
	_stroke(sheet, GroundSheet.Brush.RAMP, [Vector2(5, 12), Vector2(5, 17)])
	assert_almost_eq(sheet.ground.height_at(Vector2(5, 14.5)), -1.0, 0.1)
	assert_eq(sheet.ground.marks[58 * 96 + 20] & Ground.RAMP, Ground.RAMP)
	var back: GroundSheet = GroundSheet.from_data(JSON.parse_string(JSON.stringify(sheet.to_data())), 24.0, 24.0)
	assert_eq(back.ground.heights, sheet.ground.heights)
	back.radius = 40.0
	_stroke(back, GroundSheet.Brush.ERASE, [Vector2(12, 12)])
	for k: int in land.size():
		if absf(back.ground.heights[k] - land[k]) > 0.011:
			fail_test("erase did not put the land back")
			break
	assert_eq(back.ground.marks.count(0), back.ground.marks.size())


func test_check_lists_floating_and_buried_blocks() -> void:
	var sheet: GroundSheet = GroundSheet.new(48.0, 48.0)
	_stroke(sheet, GroundSheet.Brush.TRENCH, [Vector2(4, 12), Vector2(20, 12)])
	var data: Dictionary = {
		"format": GameMap.FORMAT, "name": "x", "table": {"width": 48, "depth": 48}, "ground": "plain", "pieces": [], "shape": sheet.to_data(),
		"blocks": [
			{"name": "Right", "center": [8, 12], "size": [1, 1, 1], "base": -2},
			{"name": "High", "center": [12, 12], "size": [1, 1, 1], "base": 0},
			{"name": "Low", "center": [30, 30], "size": [1, 1, 1], "base": -2},
		],
	}
	var errors: PackedStringArray = PackedStringArray()
	(data["shape"] as Dictionary).erase("base")
	var problems: PackedStringArray = MapCheck.problems(GameMap.parse(&"x", data, "x", errors))
	assert_eq(errors.size(), 0)
	assert_eq(problems, PackedStringArray(["High floats 2\" above the ground.", "Low is buried in the ground."]))
