class_name MatchHelper
extends RefCounted
## Test helpers for matches (brief 012): invented warbands, starting a match
## on a scenario, deploying, and playing turns through ordinary commands.

const CLAIM: String = "res://data/scenarios/claim_no_mans_land.json"
const DUMMY: String = "res://data/scenarios/dummy.json"
## The table both scenarios are played on in tests (brief 016: a map).
const MAP: String = "no_mans_land"

## Spots in the west and east zones of the 48" table that are clear of its
## low cover: the n-th model of a side goes to the n-th spot.
const WEST: Array[Vector3] = [
	Vector3(3, 0, 2), Vector3(3, 0, 4.5), Vector3(3, 0, 7), Vector3(3, 0, 9.5), Vector3(3, 0, 16), Vector3(3, 0, 18.5),
]
const EAST: Array[Vector3] = [
	Vector3(45, 0, 2), Vector3(45, 0, 4.5), Vector3(45, 0, 7), Vector3(45, 0, 9.5), Vector3(45, 0, 16), Vector3(45, 0, 18.5),
]


## A warband of `units` (each a unit id, or [unit id, [item ids]]); every
## unit without items gets a Bolt Carbine and a Hook Blade.
static func warband(units: Array, name: String = "Test warband") -> Warband:
	var models: Array = []
	for each: Variant in units:
		if each is Array:
			models.append({"unit": each[0], "items": each[1]})
		else:
			models.append({"unit": each, "items": ["bolt_carbine", "hook_blade"]})
	var errors: PackedStringArray = PackedStringArray()
	var made: Warband = Warband.parse(StringName(name.to_snake_case()), {"name": name, "models": models}, UnitCatalog.standard(), ItemCatalog.standard(), "test", errors)
	if made == null:
		push_error("MatchHelper: %s" % ", ".join(errors))
	return made


static func map(id: String = MAP) -> GameMap:
	var errors: PackedStringArray = PackedStringArray()
	var made: GameMap = GameMap.by_id(id, errors)
	if made == null:
		push_error("MatchHelper: %s" % ", ".join(errors))
	return made


static func scenario(path: String) -> Scenario:
	var errors: PackedStringArray = PackedStringArray()
	var made: Scenario = Scenario.load_file(path, errors)
	if made == null:
		push_error("MatchHelper: %s" % ", ".join(errors))
	return made


## A match of `path` between the two warbands, set up (deployment waits).
static func start(path: String, first: Warband, second: Warband, seed_value: int = 1) -> GameState:
	var errors: PackedStringArray = PackedStringArray()
	var state: GameState = MatchSetup.start(seed_value, scenario(path), map(), [first, second] as Array[Warband], errors)
	if not errors.is_empty():
		push_error("MatchHelper: %s" % ", ".join(errors))
	return state


## Deploys every model: roll-offs are rolled, the zone winner takes the zone
## of its own index (player 1 West, player 2 East), and each side places its
## next model on its next spot (`spots[player]`, WEST and EAST by default;
## the late stage's models too, from where the normal ones left off).
static func deploy(state: GameState, spots: Array = [WEST, EAST]) -> void:
	var used: Array[int] = [0, 0]
	for guard: int in 100:
		var pending: PendingDecision = state.pending
		if pending == null:
			return
		match pending.kind:
			PendingDecision.Kind.ROLL_OFF:
				run(state, RollOffCommand.new(0))
			PendingDecision.Kind.CHOOSE_ZONE:
				run(state, ChooseZoneCommand.new(pending.player, pending.player))
			PendingDecision.Kind.DEPLOY:
				var player: int = pending.player
				var entry: int = state.match_state.stage_entries(player)[0]
				var spot: Vector3 = spots[player][used[player]]
				used[player] += 1
				run(state, DeployModelCommand.new(player, entry, spot))
			_:
				return


## Ends every activation (choosing `first` to activate first, spending no
## markers) until the turn is over; then answers the end of turn the same
## way, taking Shaken (not fleeing) on a failed morale check.
static func end_turn(state: GameState, first: int = 0) -> void:
	var turn: int = state.turn.turn
	for guard: int in 200:
		if state.match_state != null and state.match_state.is_finished():
			return
		var pending: PendingDecision = state.pending
		if pending != null:
			match pending.kind:
				PendingDecision.Kind.ROLL_OFF:
					run(state, RollOffCommand.new(0))
				PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
					if state.turn.turn != turn:
						return
					run(state, ChooseFirstPlayerCommand.new(pending.player, first))
				PendingDecision.Kind.ROLL_CHOICE:
					run(state, RollChoiceCommand.new(pending.player, 0))
				PendingDecision.Kind.MOVE:
					run(state, EndActivationCommand.new(pending.player, pending.model_id))
				PendingDecision.Kind.MORALE_CHOICE:
					run(state, MoraleChoiceCommand.new(pending.player, false))
				_:
					push_error("MatchHelper: cannot settle a %s decision" % PendingDecision.Kind.keys()[pending.kind])
					return
			continue
		if state.turn.turn != turn:
			return
		var t: TurnState = state.turn
		if t.active_model_id != -1:
			run(state, EndActivationCommand.new(t.player_to_act, t.active_model_id))
			continue
		if t.player_to_act < 0:
			return
		var next: int = -1
		for model: ModelState in state.models_on_table():
			if model.player == t.player_to_act and not t.has_activated(model.id):
				next = model.id
				break
		run(state, EndActivationCommand.new(t.player_to_act, next))
	push_error("MatchHelper: the turn did not end")


## Answers the first-player choice of the turn (`first` activates first).
static func choose_first(state: GameState, first: int = 0) -> void:
	for guard: int in 10:
		var pending: PendingDecision = state.pending
		if pending == null:
			return
		if pending.kind == PendingDecision.Kind.ROLL_OFF:
			run(state, RollOffCommand.new(0))
		elif pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
			run(state, ChooseFirstPlayerCommand.new(pending.player, first))
		else:
			return


## The ids of `player`'s models, in deployment order.
static func ids_of(state: GameState, player: int) -> Array[int]:
	var result: Array[int] = []
	for model: ModelState in state.models:
		if model.player == player:
			result.append(model.id)
	return result


static func run(state: GameState, command: Command) -> CommandResult:
	var result: CommandResult = state.submit(command)
	if not result.ok():
		push_error("MatchHelper: %s rejected: %s" % [command.get_script().get_global_name(), result.error])
	return result


static func of_kind(events: Array[GameEvent], kind: GameEvent.Kind) -> Array[GameEvent]:
	var found: Array[GameEvent] = []
	for event: GameEvent in events:
		if event.kind == kind:
			found.append(event)
	return found
