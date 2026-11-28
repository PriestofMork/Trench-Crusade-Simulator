class_name MatchRecord
extends RefCounted
## A match as plain data (brief 015): its set-up (seed, scenario id, map id
## (brief 016; a save from before names none: it was on OLD_MAP), the two
## warbands as their file data) and the commands applied after the set-up,
## each as CommandData. Saves are this as JSON (ruling 10); online, the host
## sends it to a client that has to rebuild its state (rulings 8 and 9).
## build() plays it again through MatchSetup, so a record gives the same
## state, dice included, on any computer with the same rules data.

const VERSION: int = 1
## Commands that only set-up makes; never in a record's command list.
const SET_UP_TYPES: Array[String] = ["setup_match", "place_terrain", "place_model", "start_game"]


## Saves from before brief 016 name no map: they were played on this one.
const OLD_MAP: String = "no_mans_land"


## The set-up of a match: {"seed", "scenario" (its id), "map" (its id), "warbands" (two dictionaries)}.
static func setup_data(seed_value: int, scenario_id: StringName, map_id: StringName, warbands: Array[Warband]) -> Dictionary:
	var list: Array = []
	for warband: Warband in warbands:
		list.append(warband.to_data())
	return {"seed": seed_value, "scenario": String(scenario_id), "map": String(map_id), "warbands": list}


## The set-up of the match in `state`.
static func setup_of(state: GameState) -> Dictionary:
	var m: MatchState = state.match_state
	return setup_data(state.seed_value, m.scenario.id, m.map.id, m.warbands)


## The commands applied after the set-up, as data.
static func commands_of(state: GameState) -> Array:
	var first: int = set_up_size(state)
	var played: Array[Command] = []
	for i: int in range(first, state.history.size()):
		played.append(state.history[i])
	return CommandData.list_to_data(played)


## How many commands of the log are the set-up (terrain, then the match).
static func set_up_size(state: GameState) -> int:
	return state.match_state.map.terrain_count() + 1


## The whole record of the match in `state`: {"version", "setup", "commands"}.
static func of(state: GameState) -> Dictionary:
	return {"version": VERSION, "setup": setup_of(state), "commands": commands_of(state)}


## A new state from a set-up alone (no commands yet), or null with the reasons.
static func start(setup: Variant, errors: PackedStringArray, rules: Ruleset = null) -> GameState:
	if not setup is Dictionary:
		errors.append("The set-up must be an object.")
		return null
	var reader: DataReader = DataReader.new(setup)
	var seed_value: int = reader.int_of("seed", 0, 0xFFFFFFFF)
	var id: String = reader.string_of("scenario")
	var map_id: String = reader.string_of("map") if (setup as Dictionary).has("map") else OLD_MAP
	var raw: Array[Dictionary] = reader.dicts_of("warbands")
	if not reader.ok():
		errors.append("Set-up: %s" % reader.error)
		return null
	if raw.size() != 2:
		errors.append("Set-up: a match needs two warbands.")
		return null
	if rules == null:
		rules = Ruleset.standard()
	var scenario: Scenario = Scenario.by_id(id, errors)
	var map: GameMap = GameMap.by_id(map_id, errors)
	var warbands: Array[Warband] = []
	for i: int in 2:
		var warband: Warband = Warband.parse(StringName("player_%d" % (i + 1)), raw[i], rules.units, rules.items, "Player %d's warband" % (i + 1), errors)
		if warband != null:
			warbands.append(warband)
	if scenario == null or map == null or warbands.size() != 2:
		return null
	var before: int = errors.size()
	var state: GameState = MatchSetup.start(seed_value, scenario, map, warbands, errors)
	return state if errors.size() == before else null


## The state a whole record gives, or null with the reasons in `errors`.
static func build(record: Variant, errors: PackedStringArray, rules: Ruleset = null) -> GameState:
	if not record is Dictionary:
		errors.append("A saved game must be an object.")
		return null
	var data: Dictionary = record
	if not DataReader._is_whole(data.get("version")) or int(data["version"]) != VERSION:
		errors.append("Unknown saved game version %s." % str(data.get("version")).left(20))
		return null
	var state: GameState = start(data.get("setup"), errors, rules)
	if state == null:
		return null
	if not apply_all(state, data.get("commands"), errors):
		return null
	return state


## Applies the commands `list` describes to `state`, in order. False with the
## reason in `errors` if one is refused (bad data, a set-up command, or core
## rejects it).
static func apply_all(state: GameState, list: Variant, errors: PackedStringArray) -> bool:
	var before: int = errors.size()
	var commands: Array[Command] = CommandData.list_from_data(list, errors, state.rules)
	if errors.size() != before:
		return false
	for i: int in commands.size():
		var type: String = String(commands[i].to_data().get(CommandData.TYPE, ""))
		if SET_UP_TYPES.has(type):
			errors.append("Command %d: %s is set-up only." % [i + 1, type])
			return false
		var error: String = state.execute(commands[i])
		if error != "":
			errors.append("Command %d (%s) refused: %s" % [i + 1, type, error])
			return false
	return true
