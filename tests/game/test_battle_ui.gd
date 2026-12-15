extends GutTest
## Brief 026b: the plain logic of the battle screen: model names numbered
## only when they repeat, Tab's next-ready order, and the Auto interface size.

var state: GameState


func before_each() -> void:
	state = GameState.new(1)


func _put(player: int, unit_id: StringName, x: float) -> int:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(player, Vector3(x, 0, 10 + 20 * player), unit_id, [&"hook_blade"] as Array[StringName])
	assert_eq(state.execute(place), "")
	return place.placed_model_id


func test_a_name_gets_a_number_only_when_two_models_share_it() -> void:
	var a: int = _put(0, &"drill_trooper", 5)
	var lone: int = _put(0, &"lantern_runner", 10)
	var b: int = _put(0, &"drill_trooper", 15)
	var enemy: int = _put(1, &"drill_trooper", 20)
	assert_eq(ModelNames.of_id(state, a), "Drill Trooper 1")
	assert_eq(ModelNames.of_id(state, b), "Drill Trooper 2")
	assert_eq(ModelNames.of_id(state, lone), "Lantern Runner")
	assert_eq(ModelNames.of_id(state, enemy), "Drill Trooper", "counted per warband")


func test_tab_goes_through_the_ready_models_in_order_and_wraps() -> void:
	var first: int = _put(0, &"drill_trooper", 5)
	var second: int = _put(0, &"drill_trooper", 15)
	var third: int = _put(0, &"drill_trooper", 25)
	var enemy: int = _put(1, &"drill_trooper", 25)
	TurnHelper.ready_to_act(state, first)
	assert_eq(RosterPanel.next_ready(state, 0, -1), first)
	assert_eq(RosterPanel.next_ready(state, 0, first), second)
	assert_eq(RosterPanel.next_ready(state, 0, third), first, "wraps round")
	assert_eq(RosterPanel.next_ready(state, 0, first, -1), third, "Shift+Tab goes back")
	assert_eq(state.execute(EndActivationCommand.new(0, second)), "")
	assert_eq(RosterPanel.next_ready(state, 0, first), -1, "none while the other player acts")
	assert_eq(state.execute(EndActivationCommand.new(1, enemy)), "")
	assert_eq(RosterPanel.next_ready(state, 0, first), third, "an activated model is skipped")


func test_auto_interface_size() -> void:
	assert_eq(GraphicsSettings.auto_interface_scale(Vector2(1600, 900), Vector2(1920, 1080), 96), 1.0, "100% on an ordinary screen")
	var hidpi: float = GraphicsSettings.auto_interface_scale(Vector2(1600, 988), Vector2(2880, 1779), 192)
	assert_gt(hidpi, 1.0, "larger on a high-DPI screen")
	assert_lte(hidpi, 1600.0 / GraphicsSettings.ROOM.x, "as far as the panels still fit")
