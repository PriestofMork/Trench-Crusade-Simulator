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


# --- Brief 021c: lines, snapping and ramps --------------------------------------


func test_a_line_digs_what_the_brush_digs_in_one_step() -> void:
	var corners: PackedVector2Array = PackedVector2Array([Vector2(4, 4), Vector2(14, 6), Vector2(16, 18)])
	var brushed: GroundSheet = GroundSheet.new(24.0, 24.0)
	_stroke(brushed, GroundSheet.Brush.TRENCH, [corners[0], corners[1], corners[2]])
	var lined: GroundSheet = GroundSheet.new(24.0, 24.0)
	lined.brush = GroundSheet.Brush.TRENCH
	lined.line_begin()
	# The mouse wanders, corners are added, then the line ends at its last corner.
	lined.line_to(PackedVector2Array([corners[0], Vector2(9, 15)]))
	lined.line_to(PackedVector2Array([corners[0], corners[1], Vector2(2, 20)]))
	lined.line_to(PackedVector2Array([corners[0], corners[1], corners[2], corners[2]]))
	var patch: GroundSheet.Patch = lined.end()
	assert_eq(lined.ground.heights, brushed.ground.heights)
	assert_eq(lined.ground.marks, brushed.ground.marks)
	lined.put(patch, 0)
	assert_eq(lined.ground.marks.count(0), lined.ground.marks.size(), "one undo step takes it all back")


func test_snapping_to_angles_and_onto_a_trench() -> void:
	assert_almost_eq(rad_to_deg(GroundSheet.snap_angle(Vector2.from_angle(deg_to_rad(41.0)), 0.0, 15.0).angle()), 45.0, 0.001)
	var sheet: GroundSheet = GroundSheet.new(24.0, 24.0)
	_stroke(sheet, GroundSheet.Brush.TRENCH, [Vector2(4, 12), Vector2(20, 12)])
	var middle: Dictionary = sheet.trench_middle(Vector2(10, 12.7))
	assert_almost_eq((middle["at"] as Vector2).distance_to(Vector2(10, 12)), 0.0, 0.05)
	assert_almost_eq(absf((middle["way"] as Vector2).x), 1.0, 0.01, "along the trench")
	# A line drawn towards it at about 44° ends on its middle line, at 45°.
	var end: Vector2 = sheet.snap_end(Vector2(2, 2), Vector2(11.9, 11.6), 0.0, 1)
	assert_almost_eq(end.y, 12.0, 0.05)
	assert_almost_eq(end.x - 2.0, end.y - 2.0, 0.01)


func test_a_ramp_snaps_to_the_floor_and_the_ground_above() -> void:
	var sheet: GroundSheet = GroundSheet.new(24.0, 24.0)
	_stroke(sheet, GroundSheet.Brush.TRENCH, [Vector2(4, 12), Vector2(20, 12)])
	sheet.brush = GroundSheet.Brush.RAMP
	sheet.ramp_begin()
	var plan: Dictionary = sheet.ramp_plan(Vector2(10, 11), Vector2(10.2, 13.1), 1)
	assert_almost_eq(plan["low"], -2.0, 0.01)
	assert_almost_eq(plan["high"], 0.0, 0.01)
	assert_almost_eq((plan["top"] as Vector2).x, 10.0, 0.001, "turned to a 15° step")
	assert_eq(plan["problem"], "")
	sheet.ramp_to(plan)
	assert_not_null(sheet.end())
	assert_almost_eq(sheet.ground.height_at(Vector2(10, 11)), -2.0, 0.05)
	sheet.ramp_begin()
	var steep: Dictionary = sheet.ramp_plan(Vector2(14, 13.1), Vector2(14, 13.7), 1)
	assert_string_starts_with(steep["problem"], "Too steep")
