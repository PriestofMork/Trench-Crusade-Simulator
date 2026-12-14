class_name RandomSetup
extends RefCounted
## Rolling a random scenario (brief 026, ruling 3; docs/rules/random-scenarios.md),
## the first step of a match whose scenario is "random": the phase SCENARIO.
## - Each part (deployment, battlefield, victory condition, the four deeds)
##   has a Roll (RollScenarioPartCommand: D6 rolls through the pipeline, so
##   the dice tray and the log show them) or is picked by hand
##   (PickScenarioPartCommand). Only player 1 (online: the host) rolls and
##   picks; any change takes back both confirmations.
## - A victory condition banned with the deployment, or not built yet, is
##   rolled again, with a note for the briefing. Deeds: two from group A and
##   two from group B, a repeat rolled again.
## - When both players confirm the same complete parts
##   (ConfirmScenarioCommand, which carries them, so saves and replays carry
##   the parts and never roll again), RandomScenario builds the scenario
##   played and set-up goes on: Take and Hold's markers, then deployment.

const ALL: String = "all"
## Who rolls and picks.
const SETTER: int = 0
const ROLL_PARTS: Array[String] = [RandomParts.DEPLOYMENT, RandomParts.BATTLEFIELD, RandomParts.VICTORY, RandomParts.DEEDS, ALL]


## The match starts by choosing the parts.
static func begin(state: GameState, _events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.phase = MatchState.Phase.SCENARIO
	m.parts = RandomParts.empty()
	m.part_notes = {}


## The part names a pick may set: the three parts and "deed0".."deed3".
static func pick_parts() -> PackedStringArray:
	return PackedStringArray([RandomParts.DEPLOYMENT, RandomParts.BATTLEFIELD, RandomParts.VICTORY, "deed0", "deed1", "deed2", "deed3"])


## Why `player` may not change the parts now, or "".
static func change_error(state: GameState, player: int) -> String:
	var m: MatchState = state.match_state
	if m == null or m.phase != MatchState.Phase.SCENARIO:
		return "The scenario is already set."
	if state.active_roll != null or state.pending != null:
		return "A roll is under way."
	if player != SETTER:
		return "Player 1 (online: the host) rolls and picks the scenario."
	return ""


# --- Rolling ------------------------------------------------------------------------


static func roll_error(state: GameState, player: int, part: String) -> String:
	if not ROLL_PARTS.has(part):
		return "No scenario part '%s'." % part.left(20)
	return change_error(state, player)


## Rolls `part` (or every part, ALL) again from scratch.
static func roll(state: GameState, part: String, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.confirmed = [false, false]
	m.rolling = part
	if part == ALL:
		m.parts = RandomParts.empty()
		m.part_notes = {}
	elif part == RandomParts.DEEDS:
		m.parts[RandomParts.DEEDS] = ["", "", "", ""]
		m.part_notes.erase(RandomParts.DEEDS)
	else:
		m.parts[part] = ""
		m.part_notes.erase(part)
	_roll_next(state, events)


## The part the rolls under way fill next: a part name or "deedN", "" when done.
static func _next_part(m: MatchState) -> String:
	var order: Array[String] = [m.rolling]
	if m.rolling == ALL:
		order = [RandomParts.DEPLOYMENT, RandomParts.BATTLEFIELD, RandomParts.VICTORY, RandomParts.DEEDS]
	for part: String in order:
		if part == RandomParts.DEEDS:
			var deeds: Array = m.parts[RandomParts.DEEDS]
			for i: int in deeds.size():
				if String(deeds[i]) == "":
					return "deed%d" % i
		elif String(m.parts.get(part, "")) == "":
			return part
	return ""


static func _roll_next(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var part: String = _next_part(m)
	if part == "":
		m.rolling = ""
		return
	var what: String = part
	if part.begins_with("deed"):
		what = "glorious deed %d (group %s)" % [int(part.right(1)) + 1, RandomParts.SLOT_GROUPS[int(part.right(1))]]
	elif part == RandomParts.VICTORY:
		what = "victory condition"
	var request: RollRequest = RollRequest.d6(SETTER, -1, -1, &"", "Random scenario: %s" % what)
	request.on_resolved = _on_rolled
	RollPipeline.start(state, request, events)


static func _on_rolled(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var data: RandomParts = RandomParts.standard()
	var part: String = _next_part(m)
	var roll_value: int = result.total
	match part:
		RandomParts.DEPLOYMENT:
			_set_part(state, part, String(data.deployment_rolled(roll_value).get("id", "")), false, events)
		RandomParts.BATTLEFIELD:
			_set_part(state, part, String(data.battlefield_rolled(roll_value).get("id", "")), false, events)
		RandomParts.VICTORY:
			var v: Dictionary = data.victory_rolled(roll_value)
			var why: String = ""
			if not bool(v.get("built", false)):
				why = "%s is not built yet (brief 027)" % v.get("name", "?")
			else:
				why = data.ban_reason(String(m.parts[RandomParts.DEPLOYMENT]), String(v["id"])).trim_suffix(".")
			if why != "":
				var note: String = "Rolled %d: %s, so rolled again." % [roll_value, why]
				m.part_notes[RandomParts.VICTORY] = (String(m.part_notes.get(RandomParts.VICTORY, "")) + " " + note).strip_edges()
			else:
				_set_part(state, part, String(v["id"]), false, events)
		_:
			var slot: int = int(part.right(1))
			var id: String = data.deed_rolled(RandomParts.SLOT_GROUPS[slot], roll_value)
			if not (m.parts[RandomParts.DEEDS] as Array).has(id):
				_set_part(state, part, id, false, events)
	_roll_next(state, events)


# --- Picking ------------------------------------------------------------------------


static func pick_error(state: GameState, player: int, part: String, value: String) -> String:
	var error: String = change_error(state, player)
	if error != "":
		return error
	if not pick_parts().has(part):
		return "No scenario part '%s'." % part.left(20)
	var data: RandomParts = RandomParts.standard()
	var m: MatchState = state.match_state
	match part:
		RandomParts.DEPLOYMENT:
			if data.deployment(value).is_empty():
				return "No deployment '%s'." % value.left(40)
		RandomParts.BATTLEFIELD:
			if data.battlefield(value).is_empty():
				return "No battlefield type '%s'." % value.left(40)
		RandomParts.VICTORY:
			var v: Dictionary = data.victory(value)
			if v.is_empty():
				return "No victory condition '%s'." % value.left(40)
			if not bool(v.get("built", false)):
				return "%s is not built yet (brief 027)." % v["name"]
			return data.ban_reason(String(m.parts[RandomParts.DEPLOYMENT]), value)
		_:
			var slot: int = int(part.right(1))
			if not data.deed_groups.get(RandomParts.SLOT_GROUPS[slot], PackedStringArray()).has(value):
				return "Glorious deed %d must be one of group %s." % [slot + 1, RandomParts.SLOT_GROUPS[slot]]
			var deeds: Array = m.parts[RandomParts.DEEDS]
			for i: int in deeds.size():
				if i != slot and String(deeds[i]) == value:
					return "That glorious deed is already one of the four."
	if part == RandomParts.DEPLOYMENT:
		var ban: String = data.ban_reason(value, String(m.parts[RandomParts.VICTORY]))
		if ban != "":
			return ban
	return ""


static func pick(state: GameState, part: String, value: String, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.confirmed = [false, false]
	m.part_notes.erase(RandomParts.DEEDS if part.begins_with("deed") else part)
	_set_part(state, part, value, true, events)


static func _set_part(state: GameState, part: String, value: String, by_hand: bool, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	if part.begins_with("deed"):
		m.parts[RandomParts.DEEDS][int(part.right(1))] = value
	else:
		m.parts[part] = value
	var kind: String = RandomParts.DEEDS if part.begins_with("deed") else part
	events.append(GameEvent.new(GameEvent.Kind.SCENARIO_PART_SET, SETTER, -1, {
		"part": part, "id": value, "name": RandomParts.standard().name_of(kind, value), "by_hand": by_hand,
	}))


# --- Confirming --------------------------------------------------------------------


static func confirm_error(state: GameState, player: int, parts: Dictionary) -> String:
	var m: MatchState = state.match_state
	if m == null or m.phase != MatchState.Phase.SCENARIO:
		return "The scenario is already set."
	if state.active_roll != null or state.pending != null:
		return "A roll is under way."
	if m.confirmed[player]:
		return "You have already confirmed this scenario."
	if not same(parts, m.parts):
		return "The scenario has changed since: look at it again."
	return RandomParts.standard().parts_error(m.parts)


## `player` confirms; once both have, the scenario is set and set-up goes on.
static func confirm(state: GameState, player: int, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.confirmed[player] = true
	if not (m.confirmed[0] and m.confirmed[1]):
		events.append(GameEvent.new(GameEvent.Kind.SCENARIO_CONFIRMED, player, -1, {"both": false}))
		return
	var errors: PackedStringArray = PackedStringArray()
	var scenario: Scenario = RandomScenario.build(m.parts, errors)
	for part: Variant in m.part_notes:
		scenario.briefing.append(String(m.part_notes[part]))
	m.scenario = scenario
	m.phase = MatchState.Phase.DEPLOYMENT
	events.append(GameEvent.new(GameEvent.Kind.SCENARIO_CONFIRMED, player, -1, {
		"both": true, "scenario": scenario.name, "briefing": scenario.briefing.duplicate(),
	}))
	if scenario.markers > 0:
		ObjectiveMarkers.begin(state, events)
	else:
		Deployment.begin(state, events)


## Whether two sets of parts are the same.
static func same(a: Dictionary, b: Dictionary) -> bool:
	for key: String in [RandomParts.DEPLOYMENT, RandomParts.BATTLEFIELD, RandomParts.VICTORY]:
		if String(a.get(key, "")) != String(b.get(key, "")):
			return false
	var x: Variant = a.get(RandomParts.DEEDS, [])
	var y: Variant = b.get(RandomParts.DEEDS, [])
	if not x is Array or not y is Array or (x as Array).size() != (y as Array).size():
		return false
	for i: int in (x as Array).size():
		if String(x[i]) != String(y[i]):
			return false
	return true
