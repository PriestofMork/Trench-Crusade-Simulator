extends GutTest
## DEMONIC (ruling 3 of brief 010b): the model has NEGATE FIRE, through brief
## 010's generic NEGATE.

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"fire_gas_gun", {"name": "Fire Gas Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["fire", "gas"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"fire_gas_gun"] as Array[StringName])
	b = AttackHelper.place_full(state, 1, Vector3(16, 0, 7), [&"hook_blade"] as Array[StringName], [], [AttackHelper.keyword(&"demonic")] as Array[KeywordEntry])
	TurnHelper.ready_to_act(state, a)


func test_demonic_negates_fire() -> void:
	var model: ModelState = state.get_model(b)
	assert_true(model.negates(&"fire"))
	assert_false(model.negates(&"gas"))


func test_a_fire_hit_places_no_extra_blood_but_gas_still_does() -> void:
	state.dice = AttackHelper.LoadedDice.new([6, 5, 2, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b))
	var reasons: Array = AttackHelper.of_kind(result.events, GameEvent.Kind.MARKERS_GAINED).map(
		func(event: GameEvent) -> String: return String(event.data["reason"])
	)
	assert_eq(reasons, ["Gas: one more blood marker"], "no Fire marker on a DEMONIC model")
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 2, "one from the roll of 3, one from Gas")
