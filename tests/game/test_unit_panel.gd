extends GutTest
## The selected model panel (ruling 14 of brief 011), with invented units:
## the unit name, its profile with item bonuses folded in ("Armour 1 (Padded
## Coat)"), keywords (faction, rank, model keywords), abilities with their
## rule text on hover, and items; the Aim button only for a model with Aim.

var state: GameState
var hud: Hud


func before_each() -> void:
	state = GameState.new(1)
	hud = Hud.new()
	add_child_autofree(hud)


func _put(player: int, unit_id: StringName, items: Array[StringName], pos: Vector3) -> int:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(player, pos, unit_id, items)
	assert_eq(state.execute(place), "")
	return place.placed_model_id


func _texts() -> Array[String]:
	var labels: Array[Node] = hud.find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return [(labels[0] as RichTextLabel).get_parsed_text(), (labels[1] as RichTextLabel).get_parsed_text(), (labels[1] as RichTextLabel).text]


func test_the_panel_of_a_unit_with_abilities_and_items() -> void:
	var id: int = _put(0, &"lantern_runner", [&"chatter_pistol", &"padded_coat", &"plank_shield"] as Array[StringName], Vector3(10, 0, 10))
	hud.refresh(state, id)
	var texts: Array[String] = _texts()
	assert_string_contains(texts[0], "Lantern Runner")
	assert_string_contains(texts[1], "Movement 7.0\" (infantry)   Ranged +1   Melee 0   Armour 2 (Padded Coat, Plank Shield)   25 mm base")
	assert_string_contains(texts[1], "Keywords: TEST LEAGUE, TROOPER, REGENERATE(2)")
	assert_string_contains(texts[1], "Abilities: Agile, Blessed Stigmata")
	assert_string_contains(texts[2], "[hint=\"+1 die on its climb rolls, jump rolls and Dash rolls.\"][u]Agile[/u][/hint]", "the rule text on hover")
	assert_string_contains(texts[1], "Chatter Pistol: RANGED(10), 1-HANDED, PISTOL, ASSAULT, AUTOMATIC(3)", "brief 013b: the tags in order")
	assert_string_contains(texts[1], "Plank Shield: SHIELD, ARMOUR(1), HELD")


func test_own_armour_is_shown_with_the_items() -> void:
	var id: int = _put(0, &"ironclad", [&"padded_coat"] as Array[StringName], Vector3(10, 0, 10))
	hud.refresh(state, id)
	assert_string_contains(_texts()[1], "Armour 2 (own 1, Padded Coat)")
	var plain: int = _put(0, &"drill_trooper", [&"hook_blade"] as Array[StringName], Vector3(20, 0, 10))
	hud.refresh(state, plain)
	assert_string_contains(_texts()[1], "Armour 0   32 mm base")


func test_a_restricted_item_says_so() -> void:
	var id: int = _put(0, &"drill_veteran", [&"plate_harness"] as Array[StringName], Vector3(10, 0, 10))
	hud.refresh(state, id)
	assert_string_contains(_texts()[1], "Plate Harness: ARMOUR(2) (ELITE only)")
	assert_string_contains(_texts()[1], "Keywords: TEST LEAGUE, ELITE")


func test_the_aim_button_only_for_a_model_with_aim() -> void:
	var spotter: int = _put(0, &"spotter", [&"snub_pistol"] as Array[StringName], Vector3(10, 0, 10))
	var plain: int = _put(1, &"drill_trooper", [&"hook_blade"] as Array[StringName], Vector3(30, 0, 30))
	hud.refresh(state, spotter)
	var aim: Button = hud.find_child("Action_aim", true, false) as Button
	assert_not_null(aim)
	assert_true(aim.visible)
	assert_eq(aim.text, "Aim (I)")
	hud.refresh(state, plain)
	assert_false(aim.visible)
