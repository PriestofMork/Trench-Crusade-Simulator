extends GutTest
## BLESSED (X) (ruling 2 of brief 010b): the model starts the game with X
## blessing markers, capped at 6 like every marker. And model keywords come
## from data through the one registry, values and all (ruling 1).

var state: GameState


func before_each() -> void:
	state = GameState.new(1)


func _place(keywords: Array[KeywordEntry], blessing: int = 0) -> int:
	var command: PlaceModelCommand = PlaceModelCommand.new(
		0, Vector3(10, 0, 10 + 3 * state.models.size()), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"hook_blade"] as Array[StringName], [], keywords)
	)
	if blessing > 0:
		command.markers = {"blessing": blessing}
	assert_eq(state.execute(command), "")
	return command.placed_model_id


func test_starts_the_game_with_x_blessing_markers() -> void:
	var blessed: int = _place([AttackHelper.keyword(&"blessed", 2)] as Array[KeywordEntry])
	var plain: int = _place([] as Array[KeywordEntry])
	AttackHelper.place(state, 1, Vector3(30, 0, 30))
	assert_eq(state.get_model(blessed).marker_count(Markers.BLESSING), 0, "not before the game starts")
	var result: CommandResult = state.submit(StartGameCommand.new())
	assert_eq(state.get_model(blessed).marker_count(Markers.BLESSING), 2)
	assert_eq(state.get_model(plain).marker_count(Markers.BLESSING), 0)
	var gained: Array[GameEvent] = AttackHelper.of_kind(result.events, GameEvent.Kind.MARKERS_GAINED)
	assert_eq(gained.size(), 1)
	assert_eq(String(gained[0].data["reason"]), "Blessed (2)")


func test_capped_at_six() -> void:
	var many: int = _place([AttackHelper.keyword(&"blessed", 8)] as Array[KeywordEntry])
	var topped: int = _place([AttackHelper.keyword(&"blessed", 3)] as Array[KeywordEntry], 5)
	AttackHelper.place(state, 1, Vector3(30, 0, 30))
	var result: CommandResult = state.submit(StartGameCommand.new())
	assert_eq(state.get_model(many).marker_count(Markers.BLESSING), Markers.CAP)
	assert_eq(state.get_model(topped).marker_count(Markers.BLESSING), Markers.CAP, "5 and 3 more stops at 6")
	var reasons: Array = AttackHelper.of_kind(result.events, GameEvent.Kind.MARKERS_GAINED).map(
		func(event: GameEvent) -> String: return String(event.data["reason"])
	)
	assert_eq(reasons, ["Blessed (8) (at the cap of 6)", "Blessed (3) (at the cap of 6)"])


func test_model_keywords_read_from_table_data_with_values() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Profile = Profile.parse({
		"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": ["hook_blade"],
		"keywords": [{"blessed": 2}, {"regenerate": 1}, "fear", "tough", "skirmisher", "demonic", {"negate": "fear"}],
	}, "test", errors)
	assert_eq(errors, PackedStringArray())
	var ids: Array = profile.keywords.map(func(entry: KeywordEntry) -> StringName: return entry.id())
	assert_eq(ids, [&"blessed", &"regenerate", &"fear", &"tough", &"skirmisher", &"demonic", &"negate"])
	assert_eq(profile.keywords[0].value, 2)
	assert_eq(profile.keywords[0].text(), "Blessed (2)")


func test_unknown_or_bad_model_keywords_are_refused() -> void:
	for keywords: Variant in [["flying"], [{"blessed": 0}], ["blessed"], [{"fear": 2}], [{"negate": "nonsense"}]]:
		var errors: PackedStringArray = PackedStringArray()
		var profile: Profile = Profile.parse({
			"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": [], "keywords": keywords,
		}, "test", errors)
		assert_null(profile, str(keywords))
		assert_eq(errors.size(), 1, str(keywords))


func test_model_keywords_are_not_for_weapons() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var weapon: Weapon = Weapon.parse(&"bad", {"name": "Bad", "kind": "melee", "hands": 1, "keywords": ["fear"]}, "test", errors)
	assert_null(weapon)
	assert_string_contains(errors[0], "model keyword")


func test_blessing_markers_are_restored_by_undo_like_any_marker() -> void:
	var blessed: int = _place([AttackHelper.keyword(&"blessed", 2)] as Array[KeywordEntry])
	AttackHelper.place(state, 1, Vector3(30, 0, 30))
	TurnHelper.ready_to_act(state, blessed)
	assert_eq(state.get_model(blessed).marker_count(Markers.BLESSING), 2)
	state.execute(SetMarkersOverride.new(blessed, Markers.BLESSING, 0))
	assert_true(state.undo())
	assert_eq(state.get_model(blessed).marker_count(Markers.BLESSING), 2)
