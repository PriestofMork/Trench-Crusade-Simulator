extends GutTest
## Keywords on the injury roll (brief 010): CRITICAL (ruling 7) gives +2 dice
## on a critical instead of +1; DEADLY (9) one more base die (3d6, 4d6 with a
## Bloodbath); FIRE, GAS and SHRAPNEL (10) one more blood marker after the
## injury roll, even when the roll placed none (a total of 1 or less, ruling
## 24), never on a model taken Out of Action, and not on a model that
## negates the keyword (NEGATE FIRE, ruling 25).

const R32: float = 0.62992126
const E = GameEvent.Kind

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	state.rules.items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"crit_gun", {"name": "Crit Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["critical"]}),
		AttackHelper.weapon(&"deadly_gun", {"name": "Deadly Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["deadly"]}),
		AttackHelper.weapon(&"fire_gun", {"name": "Fire Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["fire"]}),
		AttackHelper.weapon(&"fire_gas_gun", {"name": "Fire Gas Gun", "category": "ranged", "hands": 2, "range": 24, "keywords": ["fire", "gas"]}),
	] as Array[Weapon])
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"crit_gun"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 7), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(state, a)


func _shoot(weapon: StringName, faces: Array[int]) -> CommandResult:
	state.get_model(a).weapons = [weapon] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new(faces)
	return state.submit(BeginActionCommand.new(0, a, &"shoot", b))


func _injury(events: Array[GameEvent]) -> RollResult:
	return AttackHelper.rolls_of(events, RollRequest.Kind.INJURY)[0]


func test_critical_gives_two_injury_dice_on_a_critical() -> void:
	var injury: RollResult = _injury(_shoot(&"crit_gun", [6, 6, 1, 1, 1, 1]).events)
	assert_eq(AttackHelper.sources(injury.modifiers), [&"critical", &"critical"] as Array[StringName], "the usual one and the keyword's")
	assert_eq(injury.dice.size(), 4, "2d6 at +2")
	assert_eq(AttackHelper.modifier(injury.modifiers, &"critical").label, "Critical hit")


func test_critical_does_nothing_without_a_critical() -> void:
	var injury: RollResult = _injury(_shoot(&"crit_gun", [6, 5, 1, 1]).events)
	assert_eq(injury.modifiers.size(), 0)


func test_deadly_adds_a_base_die() -> void:
	var injury: RollResult = _injury(_shoot(&"deadly_gun", [6, 5, 1, 1, 1]).events)
	assert_eq(injury.dice_kept, 3, "3d6")
	assert_eq(AttackHelper.modifier(injury.modifiers, &"deadly").label, "Deadly: one more base die")


func test_deadly_with_a_bloodbath_is_four_dice() -> void:
	state.get_model(b).set_markers(Markers.BLOOD, 6)
	state.get_model(a).weapons = [&"deadly_gun"] as Array[StringName]
	state.dice = AttackHelper.LoadedDice.new([6, 5, 1, 1, 1, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_CHOICE)
	var events: Array[GameEvent] = state.submit(RollChoiceCommand.new(0, 0, [6, 1] as Array[int])).events
	assert_eq(_injury(events).dice_kept, 4, "4d6")


func test_fire_adds_a_blood_marker_after_the_injury() -> void:
	var result: CommandResult = _shoot(&"fire_gun", [6, 5, 2, 1])
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 2, "one from the roll of 3, one from Fire")
	var gained: Array[GameEvent] = AttackHelper.of_kind(result.events, E.MARKERS_GAINED)
	assert_eq(gained.size(), 1)
	assert_eq(String(gained[0].data["reason"]), "Fire: one more blood marker")
	var kinds: Array[GameEvent.Kind] = GameEvent.kinds(result.events)
	assert_true(kinds.find(E.MARKERS_GAINED) > kinds.find(E.INJURY_APPLIED), "after the injury result")


func test_fire_adds_its_marker_even_when_the_roll_has_no_effect() -> void:
	state.get_model(b).armour = 3
	_shoot(&"fire_gun", [6, 5, 1, 1])
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 1, "the total of -1 placed nothing; Fire one")


func test_fire_places_nothing_on_a_model_taken_out_of_action() -> void:
	var result: CommandResult = _shoot(&"fire_gun", [6, 5, 6, 6])
	assert_true(state.get_model(b).out_of_action)
	assert_eq(AttackHelper.of_kind(result.events, E.MARKERS_GAINED).size(), 0)


func test_each_keyword_adds_its_own_marker() -> void:
	_shoot(&"fire_gas_gun", [6, 5, 2, 1])
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 3)


func test_negate_fire_on_the_target() -> void:
	state.get_model(b).keywords = [AttackHelper.keyword(&"negate", [&"fire"] as Array[StringName])] as Array[KeywordEntry]
	_shoot(&"fire_gas_gun", [6, 5, 2, 1])
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 2, "the roll's and Gas's; Fire is ignored")


func test_gas_on_a_grenade_and_shrapnel_on_a_melee_weapon() -> void:
	state.get_model(a).weapons = [&"choke_grenade"] as Array[StringName]
	state.get_model(b).position = Vector3(16, 0, 10)
	state.dice = AttackHelper.LoadedDice.new([6, 5, 2, 1])
	assert_eq(state.execute(BeginActionCommand.new(0, a, &"shoot", b)), "")
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 2)
	var melee: GameState = GameState.new(1)
	var x: int = AttackHelper.place(melee, 0, Vector3(10, 0, 10), [&"burr_flail"] as Array[StringName])
	var y: int = AttackHelper.place(melee, 1, Vector3(10 + 2 * R32 + 0.5, 0, 10), [&"hook_blade"] as Array[StringName])
	TurnHelper.ready_to_act(melee, x)
	melee.dice = AttackHelper.LoadedDice.new([6, 5, 2, 1])
	assert_eq(melee.execute(BeginActionCommand.new(0, x, &"fight")), "")
	assert_eq(melee.get_model(y).marker_count(Markers.BLOOD), 2)


func test_undo_takes_the_extra_marker_back() -> void:
	_shoot(&"fire_gun", [6, 5, 2, 1])
	assert_true(state.undo())
	assert_eq(state.get_model(b).marker_count(Markers.BLOOD), 0)
