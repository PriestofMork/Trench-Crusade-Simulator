extends GutTest
## The modifiers of a ranged attack roll (ruling 5 of brief 009), each from a
## provider: Ranged characteristic, weapon, long range, cover, elevated, a
## Down attacker; and cover itself (ruling 6).

const R32: float = 0.62992126
const R60: float = 1.18110236

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"snub_pistol"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(15, 0, 10))


func _model(id: int) -> ModelState:
	return state.get_model(id)


func _modifiers(attacker: int = -1, target: int = -1) -> Array[RollModifier]:
	var shooter: ModelState = _model(a if attacker == -1 else attacker)
	var request: RollRequest = Attacks.attack_request(state, shooter, _model(b if target == -1 else target), 0, Attacks.RANGED)
	return RollPipeline.modifiers_for(state, request)


func _sources(attacker: int = -1, target: int = -1) -> Array[StringName]:
	return AttackHelper.sources(_modifiers(attacker, target))


func _dice(source: StringName) -> int:
	for modifier: RollModifier in _modifiers():
		if modifier.source == source:
			return modifier.dice
	return 0


func _dice_of(modifiers: Array[RollModifier], source: StringName) -> int:
	for modifier: RollModifier in modifiers:
		if modifier.source == source:
			return modifier.dice
	return 0


func test_in_the_open_at_short_range_there_are_none() -> void:
	assert_eq(_sources(), [] as Array[StringName])


func test_the_ranged_characteristic() -> void:
	_model(a).ranged = 2
	assert_eq(_sources(), [&"ranged_characteristic"] as Array[StringName])
	assert_eq(_dice(&"ranged_characteristic"), 2)
	_model(a).ranged = -1
	assert_eq(_dice(&"ranged_characteristic"), -1)


func test_the_weapons_dice_keyword() -> void:
	_model(a).weapons = [&"bolt_carbine"] as Array[StringName]
	assert_eq(_sources(), [&"dice"] as Array[StringName])
	assert_eq(_dice(&"dice"), 1)


func test_long_range_is_more_than_half_the_range() -> void:
	# The pistol reaches 10": exactly 5" edge to edge is not long range.
	_model(b).position = Vector3(10 + 2 * R32 + 5.0, 0, 10)
	assert_eq(_sources(), [] as Array[StringName])
	_model(b).position = Vector3(10 + 2 * R32 + 5.1, 0, 10)
	assert_eq(_sources(), [&"long_range"] as Array[StringName])
	assert_eq(_dice(&"long_range"), -1)


func test_elevated_is_3_inches_above_the_target_floor() -> void:
	AttackHelper.piece(state, Vector2(30, 10), Vector3(3, 3, 3))
	AttackHelper.piece(state, Vector2(30, 20), Vector3(3, 2.9, 3))
	var high: int = AttackHelper.place(state, 0, Vector3(30, 3, 10), [&"snub_pistol"] as Array[StringName])
	var lower: int = AttackHelper.place(state, 0, Vector3(30, 2.9, 20), [&"snub_pistol"] as Array[StringName])
	var target: int = AttackHelper.place(state, 1, Vector3(35, 0, 15), [&"snub_pistol"] as Array[StringName])
	assert_true(_sources(high, target).has(&"elevated"))
	assert_eq(_dice_of(_modifiers(high, target), &"elevated"), 1)
	assert_false(_sources(lower, target).has(&"elevated"), "2.9\" is not enough")
	assert_false(_sources(target, high).has(&"elevated"), "shooting up is not elevated")


func test_a_down_attacker_gets_minus_one() -> void:
	_model(a).down = true
	assert_eq(_sources(), [&"down"] as Array[StringName])


func test_cover() -> void:
	AttackHelper.piece(state, Vector2(15 - R32 - 0.35, 10), Vector3(0.5, 1.0, 3))
	assert_eq(_sources(), [&"cover"] as Array[StringName])
	assert_eq(_dice(&"cover"), -1)


func test_all_together() -> void:
	AttackHelper.piece(state, Vector2(25, 40), Vector3(3, 3, 3))
	var high: int = AttackHelper.place(state, 0, Vector3(25, 3, 40), [&"bolt_carbine"] as Array[StringName], 32, 1)
	_model(high).down = true
	# 12" from the carbine (22"): long range; behind a sandbag.
	var target: int = AttackHelper.place(state, 1, Vector3(25 - 2 * R32 - 12.0, 0, 40))
	AttackHelper.piece(state, Vector2(25 - 2 * R32 - 12.0 + R32 + 0.35, 40), Vector3(0.5, 1.0, 3))
	var found: Array[StringName] = AttackHelper.sources(_modifiers(high, target))
	for source: StringName in [&"ranged_characteristic", &"dice", &"long_range", &"cover", &"elevated", &"down"]:
		assert_true(found.has(source), "has %s" % source)
	var net: int = 0
	for modifier: RollModifier in _modifiers(high, target):
		net += modifier.dice
	assert_eq(net, 1 + 1 - 1 - 1 + 1 - 1)


func test_melee_rules_do_not_apply_to_shots() -> void:
	# A defended obstacle is melee only; an off-hand flag is never set on a shot.
	AttackHelper.piece(state, Vector2(15 - R32 - 0.35, 10), Vector3(0.5, 1.0, 3))
	assert_false(_sources().has(&"defended_obstacle"))
	assert_false(_sources().has(&"off_hand"))


# Cover (ruling 6): the piece's base-width tag, its height, 1", between, and
# the whole base not visible.

func _in_cover(attacker: int = -1, target: int = -1) -> bool:
	return Cover.in_cover(state, _model(a if attacker == -1 else attacker), _model(b if target == -1 else target))


func test_in_cover_behind_a_wide_enough_piece() -> void:
	AttackHelper.piece(state, Vector2(15 - R32 - 0.35, 10), Vector3(0.5, 1.0, 3), 0.0, 40)
	assert_true(_in_cover(), "a 32 mm base behind a piece tagged 40 mm")


func test_no_cover_from_a_piece_too_narrow_for_the_base() -> void:
	var big: int = AttackHelper.place(state, 1, Vector3(15, 0, 20), [&"hook_blade"] as Array[StringName], 60)
	var piece: TerrainPiece = AttackHelper.piece(state, Vector2(15 - R60 - 0.35, 20), Vector3(0.5, 1.0, 3), 0.0, 40)
	var shooter: int = AttackHelper.place(state, 0, Vector3(10, 0, 20), [&"snub_pistol"] as Array[StringName])
	assert_false(_in_cover(shooter, big), "a 60 mm base gets no cover from a 40 mm piece")
	assert_false(_sources(shooter, big).has(&"cover"))
	piece.cover_max_base_mm = 60
	assert_true(_in_cover(shooter, big), "but from one tagged 60 mm")
	piece.cover_max_base_mm = TerrainPiece.COVERS_EVERY_BASE
	assert_true(_in_cover(shooter, big), "and from one with no tag")


func test_no_cover_when_the_piece_is_behind_the_target() -> void:
	AttackHelper.piece(state, Vector2(15 + R32 + 0.35, 10), Vector3(0.5, 1.0, 3))
	assert_false(_in_cover())


func test_no_cover_from_a_piece_more_than_1_inch_away() -> void:
	AttackHelper.piece(state, Vector2(15 - R32 - 1.35, 10), Vector3(0.5, 1.0, 3))
	assert_false(_in_cover(), "1.1\" from the base edge")
	AttackHelper.piece(state, Vector2(15 - R32 - 1.25, 10), Vector3(0.5, 1.0, 3))
	assert_true(_in_cover(), "exactly 1\" is within")


func test_pieces_under_half_an_inch_are_ignored() -> void:
	AttackHelper.piece(state, Vector2(15 - R32 - 0.35, 10), Vector3(0.5, 0.45, 3))
	assert_false(_in_cover())
	AttackHelper.piece(state, Vector2(15 - R32 - 0.85, 10), Vector3(0.5, 0.5, 3))
	assert_true(_in_cover(), "exactly 1/2\" counts")


func test_no_cover_when_the_whole_base_is_visible() -> void:
	# From a 6" tower close by, the shooter sees over a 0.6" wall 0.87" in
	# front of the target: the wall is between and within 1", but every
	# point of the base is seen.
	AttackHelper.piece(state, Vector2(10, 30), Vector3(2, 6, 2))
	var high: int = AttackHelper.place(state, 0, Vector3(10, 6, 30), [&"snub_pistol"] as Array[StringName])
	var target: int = AttackHelper.place(state, 1, Vector3(16, 0, 30))
	AttackHelper.piece(state, Vector2(14.35, 30), Vector3(0.3, 0.6, 3))
	assert_eq(Cover.covering_pieces(state, _model(high), _model(target)).size(), 1, "conditions 1 and 2 hold")
	assert_true(state.rules.sight.sees_whole_base(state, _model(high), _model(target)))
	assert_false(_in_cover(high, target))


func test_models_never_give_cover() -> void:
	AttackHelper.place(state, 0, Vector3(12.8, 0, 10.4), [&"hook_blade"] as Array[StringName])
	assert_false(state.rules.sight.sees_whole_base(state, _model(a), _model(b)), "part of the base is hidden by the model")
	assert_false(_in_cover(), "but no piece: no cover")


func test_the_sight_check_decides_the_third_condition() -> void:
	AttackHelper.piece(state, Vector2(15 - R32 - 0.35, 10), Vector3(0.5, 1.0, 3))
	state.rules.sight = AlwaysSight.new()
	assert_false(_in_cover(), "a sight that sees the whole base: no cover")
