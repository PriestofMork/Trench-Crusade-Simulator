extends GutTest
## NEGATE (X) (ruling 25 of brief 010): generic for any keyword, on the
## model's own items and on attacks against it. And the roll resolver and
## pipeline still name no rule: no keyword, no weapon, no action.

const RESOLVER_FILES: Array[String] = ["res://core/rolls/roll_resolver.gd", "res://core/rolls/roll_pipeline.gd"]
## Roll words that are the resolver's own (a risky roll, a critical), not keywords.
const ROLL_WORDS: Array[StringName] = [&"risky", &"critical"]

var state: GameState
var a: int
var b: int


func before_each() -> void:
	state = GameState.new(1)
	a = AttackHelper.place(state, 0, Vector3(10, 0, 10), [&"rivet_gun"] as Array[StringName])
	b = AttackHelper.place(state, 1, Vector3(16, 0, 10), [&"hook_blade"] as Array[StringName], 32, 0, 0, 2)
	TurnHelper.ready_to_act(state, a)


func test_negate_any_keyword_on_attacks_against_the_model() -> void:
	state.get_model(b).keywords = [AttackHelper.keyword(&"negate", [&"armour_piercing"] as Array[StringName])] as Array[KeywordEntry]
	state.dice = AttackHelper.LoadedDice.new([6, 5, 4, 4, 1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b))
	var injury: RollResult = AttackHelper.rolls_of(result.events, RollRequest.Kind.INJURY)[0]
	assert_null(AttackHelper.modifier(injury.modifiers, &"armour_piercing"))
	assert_eq(injury.total, 6, "Armour 2 in full")


func test_negate_on_the_attacker_ignores_its_own_weapon_keyword() -> void:
	state.get_model(a).keywords = [AttackHelper.keyword(&"negate", [&"automatic"] as Array[StringName])] as Array[KeywordEntry]
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1, 1, 1, 1])
	var result: CommandResult = state.submit(BeginActionCommand.new(0, a, &"shoot", b))
	assert_eq(AttackHelper.of_kind(result.events, GameEvent.Kind.ATTACK_STARTED).size(), 1, "one attack, not three")


func test_negated_by_reads_every_model_keyword() -> void:
	var model: ModelState = state.get_model(b)
	model.keywords = [AttackHelper.keyword(&"strong"), AttackHelper.keyword(&"negate", [&"fire", &"gas"] as Array[StringName])] as Array[KeywordEntry]
	for id: StringName in [&"heavy", &"fire", &"gas"]:
		assert_true(model.negates(id), String(id))
	assert_false(model.negates(&"shrapnel"))


func test_the_roll_resolver_names_no_rule() -> void:
	# Names as the code would write them: string literals of keyword, action
	# and weapon ids and keyword labels, keyword class names, and some words.
	var names: Array[String] = []
	for keyword: Keyword in KeywordRegistry.standard().all():
		if ROLL_WORDS.has(keyword.id):
			continue
		names.append("\"%s\"" % keyword.id)
		names.append("\"%s\"" % keyword.label.to_lower())
		names.append(keyword.label.to_lower().replace(" ", "") + "keyword")
	for action: ActionDef in state.rules.actions:
		names.append("\"%s\"" % action.id)
	for id: StringName in WeaponCatalog.standard().ids():
		names.append("\"%s\"" % id)
	names.append_array(["keyword", "weapon", "bloodbath", "armour", "charge", "melee"])
	for path: String in RESOLVER_FILES:
		var code: String = _code_only(FileAccess.get_file_as_string(path)).to_lower()
		for name: String in names:
			assert_false(code.contains(name), "%s names '%s'" % [path, name])


func test_the_attack_resolution_names_no_keyword() -> void:
	var code: String = _code_only(FileAccess.get_file_as_string("res://core/attacks/attacks.gd")).to_lower()
	for keyword: Keyword in KeywordRegistry.standard().all():
		if ROLL_WORDS.has(keyword.id):
			continue
		assert_false(code.contains("&\"%s\"" % keyword.id), "attacks.gd names keyword '%s'" % keyword.id)
		assert_false(code.contains(keyword.label.to_lower() + "keyword"), "attacks.gd names %s" % keyword.label)


## The text without comments (a line's part from the first #).
static func _code_only(text: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var at: int = line.find("#")
		lines.append(line if at == -1 else line.substr(0, at))
	return "\n".join(lines)
