extends GutTest
## Brief 009: the Shoot and Fight mode controllers and the selected model's
## profile, on the test table (model ids as in height_test_table.json: 44
## shoots 45 behind the sandbag; 53 with two Hook Blades is in melee with 54).

var main: Node3D


func before_each() -> void:
	main = load("res://game/main.tscn").instantiate()
	main.include_private = false
	add_child_autoqfree(main)


## Brings the game to where `id`'s player may act with it.
func _ready_to_act(id: int) -> void:
	var state: GameState = main.state
	TurnHelper.ready_to_act(state, id)
	main.session().sender.state_changed.emit()
	main.select_model(id)


func test_shoot_mode_marks_the_targets_and_shows_what_the_roll_needs() -> void:
	_ready_to_act(44)
	assert_eq(main.enter_mode(main.shoot), "")
	var shoot: ShootMode = main.shoot
	assert_eq(shoot.slot(), 0, "its only ranged weapon")
	assert_true(shoot.targets().has(45))
	assert_eq(shoot.targets()[45], "")
	assert_eq(shoot.label_text(45), "can shoot")
	gut.p("opening shoot mode: %.1f ms (budget 20 ms; reported, not asserted)" % shoot.build_ms)
	assert_eq(shoot.request(45), "")
	var sources: Array[StringName] = AttackHelper.sources(shoot.target_modifiers())
	assert_true(sources.has(&"long_range"))
	assert_true(sources.has(&"cover"))
	assert_string_contains(shoot.label_text(45), "Long range")
	assert_string_contains(shoot.label_text(45), "Target in cover")
	assert_string_contains(main.confirm_text(), "Shoot model 45")
	assert_eq(shoot.confirm(), "")
	assert_eq(main.state.turn.actions_used, [&"shoot"] as Array[StringName])
	assert_false(main.shoot.active, "back to Move")


func test_a_model_in_melee_cannot_open_shoot_mode() -> void:
	_ready_to_act(53)
	assert_ne(main.enter_mode(main.shoot), "")
	assert_false(main.shoot.active)


func test_fight_mode_lists_the_weapons_in_order() -> void:
	_ready_to_act(53)
	assert_eq(main.enter_mode(main.fight), "")
	var text: String = main.confirm_text()
	assert_string_contains(text, "1. Hook Blade")
	assert_string_contains(text, "2. Hook Blade")
	assert_string_contains(text, "off hand")
	assert_eq(main.fight.confirm(), "")
	assert_eq(main.state.turn.actions_used, [&"fight"] as Array[StringName])


func test_the_panel_shows_the_profile_and_weapons() -> void:
	_ready_to_act(45)
	var details: RichTextLabel = main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)[1]
	assert_string_contains(details.get_parsed_text(), "Armour 1 (Padded Coat)", "item bonuses folded in")
	assert_string_contains(details.get_parsed_text(), "Padded Coat: armour, Armour +1")
	assert_string_contains(main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)[0].get_parsed_text(), "Drill Trooper")
	assert_string_contains(details.get_parsed_text(), "Snub Pistol: ranged, 1 hand, 10\"")
	assert_string_contains(details.get_parsed_text(), "Hook Blade: melee, 1 hand")
