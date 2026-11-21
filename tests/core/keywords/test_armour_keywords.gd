extends GutTest
## ARMOUR PIERCING and IGNORE ARMOUR (rulings 1 and 2 of brief 010): Armour
## counts as 1 lower (not below 0, several sources stacking) or as 0, each
## shown as a tray line of its own; the cap of 3 applies after them.

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	var stacked: Weapon = AttackHelper.weapon(&"double_pierce", {"name": "Double Pierce", "category": "ranged", "hands": 1, "range": 24, "keywords": ["armour_piercing"]})
	stacked.keywords.append(AttackHelper.keyword(&"armour_piercing"))
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"pierce", {"name": "Pierce", "category": "ranged", "hands": 1, "range": 24, "keywords": ["armour_piercing"]}),
		AttackHelper.weapon(&"ignore", {"name": "Ignore", "category": "ranged", "hands": 1, "range": 24, "keywords": ["ignore_armour"]}),
		AttackHelper.weapon(&"both", {"name": "Both", "category": "ranged", "hands": 1, "range": 24, "keywords": ["armour_piercing", "ignore_armour"]}),
		stacked,
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"pierce", &"ignore"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _injury(weapon: StringName, armour: int, injury_faces: Array[int]) -> RollResult:
	state.get_model(a).weapons = [weapon] as Array[StringName]
	state.get_model(b).armour = armour
	var faces: Array[int] = [6, 5]
	faces.append_array(injury_faces)
	state.dice = AttackHelper.LoadedDice.new(faces)
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b, false, Transitions.DescentMode.DROP, 0))
	assert_eq(result.error, "")
	return AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0]


func test_armour_piercing_lowers_armour_by_one_with_its_own_tray_line() -> void:
	var injury: RollResult = _injury(&"pierce", 2, [4, 4])
	assert_eq(injury.total, 7, "8 minus Armour 1")
	var line: RollModifier = AttackHelper.modifier(injury.modifiers, &"armour_piercing")
	assert_eq(line.label, "Armour Piercing: Armour 2 → 1")
	assert_eq(line.total, 1)
	assert_true(state.get_model(b).down, "7: Down")


func test_armour_piercing_not_below_zero() -> void:
	var injury: RollResult = _injury(&"pierce", 0, [4, 4])
	assert_eq(injury.total, 8)
	assert_null(AttackHelper.modifier(injury.modifiers, &"armour_piercing"), "nothing to pierce")


func test_several_armour_piercing_sources_stack_and_stop_at_zero() -> void:
	var injury: RollResult = _injury(&"double_pierce", 2, [3, 3])
	assert_eq(injury.total, 6, "Armour 2 counts as 0")
	state.undo()
	injury = _injury(&"double_pierce", 1, [3, 3])
	assert_eq(injury.total, 6, "Armour 1: once to 0, then nothing more")
	assert_eq(injury.modifiers.size(), 2, "the Armour line and one piercing line")


func test_ignore_armour_counts_as_zero() -> void:
	var injury: RollResult = _injury(&"ignore", 3, [3, 3])
	assert_eq(injury.total, 6)
	assert_eq(AttackHelper.modifier(injury.modifiers, &"ignore_armour").label, "Ignore Armour: Armour 3 → 0")


func test_ignore_armour_with_armour_piercing() -> void:
	var injury: RollResult = _injury(&"both", 2, [3, 3])
	assert_eq(injury.total, 6, "0 either way")


func test_the_cap_applies_after_the_keywords() -> void:
	# Armour 5 counts as 4 after piercing; at most 3 is taken off either way.
	var injury: RollResult = _injury(&"pierce", 5, [4, 4])
	assert_eq(injury.total, 5)
	assert_eq(AttackHelper.modifier(injury.modifiers, &"armour_piercing").total, 0, "nothing given back above the cap")
