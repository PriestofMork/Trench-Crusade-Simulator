class_name CommandData
extends RefCounted
## Commands as plain data and back (ruling 3 of brief 015): each command's
## to_data() gives a dictionary with its "type" and only numbers, strings,
## bools, lists and dictionaries; from_data() turns such a dictionary back
## into a command, checking every field (DataReader). Unknown types and bad
## fields are refused with the reason. Nothing is ever loaded or made from
## the data other than the command itself.

const TYPE: String = "type"


## Every command type by its data name (the command class's static from_data).
static func types() -> Dictionary[String, Callable]:
	return {
		"begin_action": BeginActionCommand.from_data,
		"shoot_point": ShootPointCommand.from_data,
		"choose_attack": ChooseAttackCommand.from_data,
		"choose_attack_order": ChooseAttackOrderCommand.from_data,
		"choose_contact": ChooseContactCommand.from_data,
		"choose_first_player": ChooseFirstPlayerCommand.from_data,
		"choose_option": ChooseOptionCommand.from_data,
		"choose_zone": ChooseZoneCommand.from_data,
		"decline_move": DeclineMoveCommand.from_data,
		"deploy_model": DeployModelCommand.from_data,
		"end_activation": EndActivationCommand.from_data,
		"morale_choice": MoraleChoiceCommand.from_data,
		"move": MoveCommand.from_data,
		"line_move": LineMoveCommand.from_data,
		"place_model": PlaceModelCommand.from_data,
		"place_terrain": PlaceTerrainCommand.from_data,
		"place_deployable": PlaceDeployableCommand.from_data,
		"roll_choice": RollChoiceCommand.from_data,
		"roll_off": RollOffCommand.from_data,
		"scatter": ScatterCommand.from_data,
		"setup_match": SetupMatchCommand.from_data,
		"start_game": StartGameCommand.from_data,
		"down_result_override": DownResultOverride.from_data,
		"set_down_override": SetDownOverride.from_data,
		"set_ground": SetGroundCommand.from_data,
		"set_markers_override": SetMarkersOverride.from_data,
		"set_warband_flag_override": SetWarbandFlagOverride.from_data,
		"roll_scenario_part": RollScenarioPartCommand.from_data,
		"pick_scenario_part": PickScenarioPartCommand.from_data,
		"confirm_scenario": ConfirmScenarioCommand.from_data,
		"place_marker": PlaceMarkerCommand.from_data,
		"set_groups": SetGroupsCommand.from_data,
		"activate_reserve": ActivateReserveCommand.from_data,
		"place_reserve": PlaceReserveCommand.from_data,
		"end_turn": EndTurnCommand.from_data,
	}


## The command `data` describes, or null with the reason added to `errors`.
## `rules` is needed for the set-up command (its warbands are checked).
static func from_data(data: Variant, errors: PackedStringArray, rules: Ruleset = null) -> Command:
	if not data is Dictionary:
		errors.append("A command must be an object.")
		return null
	var dict: Dictionary = data
	var type: Variant = dict.get(TYPE)
	var known: Dictionary[String, Callable] = types()
	if not type is String or not known.has(type):
		errors.append("Unknown command type %s." % str(type).left(40))
		return null
	var reader: DataReader = DataReader.new(dict, rules)
	var command: Command = known[type].call(reader)
	if not reader.ok() or command == null:
		errors.append("%s: %s" % [type, reader.error if reader.error != "" else "refused"])
		return null
	return command


## The commands of `list` (each to_data()).
static func list_to_data(commands: Array[Command]) -> Array:
	var result: Array = []
	for command: Command in commands:
		result.append(command.to_data())
	return result


## The commands `list` describes; empty with the reason in `errors` if any is refused.
static func list_from_data(list: Variant, errors: PackedStringArray, rules: Ruleset = null) -> Array[Command]:
	var result: Array[Command] = []
	if not list is Array:
		errors.append("A command list must be a list.")
		return result
	for each: Variant in list:
		var command: Command = from_data(each, errors, rules)
		if command == null:
			return [] as Array[Command]
		result.append(command)
	return result


## The player who sends `command` (its `player` field), or -1 for a command
## that has none (set-up, overrides that name no player).
static func sender_of(command: Command) -> int:
	if command is OverrideCommand or command is SetupMatchCommand or command is SetGroundCommand or command is PlaceTerrainCommand or command is PlaceModelCommand:
		return -1
	var value: Variant = command.get("player")
	return int(value) if value != null else -1
