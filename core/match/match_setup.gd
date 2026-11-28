class_name MatchSetup
extends RefCounted
## Builds a match through commands (brief 012): a new GameState of the
## scenario's table size with the seed, the map's terrain (brief 016), then
## SetupMatchCommand with the two warbands. A game is its seed, its table
## size and its command list (GameState.history): replay() plays one again.


## A new state for `scenario` on `map`, set up for `warbands` (player 1's
## first), with its commands applied. Rejections are added to `errors`.
static func start(
	seed_value: int, scenario: Scenario, map: GameMap, warbands: Array[Warband], errors: PackedStringArray = PackedStringArray()
) -> GameState:
	var state: GameState = GameState.new(seed_value, scenario.table_width, scenario.table_depth)
	for command: Command in commands(scenario, map, warbands):
		var error: String = state.execute(command)
		if error != "":
			errors.append(error)
	return state


## The commands that set up `scenario` on `map` with `warbands`: the map's
## terrain (GameMap.commands()), then the match.
static func commands(scenario: Scenario, map: GameMap, warbands: Array[Warband]) -> Array[Command]:
	var result: Array[Command] = map.commands() if map != null else [] as Array[Command]
	result.append(SetupMatchCommand.new(scenario, map, warbands))
	return result


## Plays a game again from its seed, table size and commands; returns the
## new state (the first rejection, if any, in `errors`).
static func replay(
	seed_value: int, table_width: float, table_depth: float, history: Array[Command], errors: PackedStringArray = PackedStringArray()
) -> GameState:
	var state: GameState = GameState.new(seed_value, table_width, table_depth)
	for command: Command in history:
		var error: String = state.execute(command)
		if error != "":
			errors.append(error)
			break
	return state


## Loads the scenario, map and warband files and starts the match; null with
## the reasons in `errors` if any file is refused.
static func from_files(
	seed_value: int, scenario_path: String, map_path: String, warband_paths: PackedStringArray, errors: PackedStringArray,
	rules: Ruleset = null
) -> GameState:
	if rules == null:
		rules = Ruleset.standard()
	var scenario: Scenario = Scenario.load_file(scenario_path, errors)
	var map: GameMap = GameMap.load_file(map_path, errors)
	var warbands: Array[Warband] = []
	for path: String in warband_paths:
		var warband: Warband = Warband.load_file(path, rules.units, rules.items, errors)
		if warband != null:
			warbands.append(warband)
	if scenario == null or map == null or warbands.size() != 2:
		return null
	return start(seed_value, scenario, map, warbands, errors)
