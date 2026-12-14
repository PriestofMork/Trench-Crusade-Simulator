class_name MatchState
extends RefCounted
## The state of a whole match (brief 012) beside the turn state: the
## scenario and warbands, the zones, deployment, where the end of a turn has
## got to, victory points, glorious deeds and the result. Lives on
## GameState.match_state (null for the test table); changed only by
## commands and the rules they run (MatchFlow, Deployment, Morale, the VP
## sources). Undo snapshots take a copy().

enum Phase {
	## Zones and placing models (Deployment).
	DEPLOYMENT,
	## Turns and activations (TurnFlow).
	PLAY,
	## After the last activation of a turn: morale, end-of-turn VP, then the
	## next turn or the end of the game (MatchFlow; ruling 13).
	END_OF_TURN,
	## Over: `winner` and `end_reason` say how. No command but undo.
	FINISHED,
	## Brief 026: a random scenario's parts are being rolled or chosen
	## (RandomSetup); deployment follows once both players confirm.
	SCENARIO,
}

## Where the end of a turn has got to.
enum EndStep { MORALE, VP, NEXT }

## No winner: a draw.
const DRAW: int = -1

## Fixed for the match (shared by copies).
var scenario: Scenario
## The map it is played on (brief 016).
var map: GameMap
var warbands: Array[Warband] = []
## Per objective of the scenario: the ids of its terrain pieces.
var objective_pieces: Array[PackedInt32Array] = []

var phase: Phase = Phase.DEPLOYMENT
## The zone (an index into scenario.zones) of each player, -1 until decided.
var zones: Array[int] = [-1, -1]
## Per player, the warband entries (indices) still to place in the current
## stage, and those held back for the late stage (INFILTRATOR).
var to_place: Array[Array] = [[], []]
var late: Array[Array] = [[], []]
## Whether the late stage (INFILTRATOR) is under way.
var late_stage: bool = false
## The player who placed the last model, -1 before any.
var last_placer: int = -1
## Each deployed model's player and warband entry: model id -> [player, entry].
var placed: Dictionary[int, Array] = {}

var end_step: EndStep = EndStep.MORALE
## The players still to make (or be considered for) their morale check this
## end of turn, in order.
var morale_queue: Array[int] = []

var vp: Array[int] = [0, 0]
## Every VP scored: {"turn", "player", "amount", "source", "text"}.
var vp_log: Array[Dictionary] = []
## Per deed id, whether each player has completed it: [bool, bool].
var deeds: Dictionary[StringName, Array] = {}
## What each VP source keeps between events, by source id (VpSource).
var scratch: Dictionary[StringName, Dictionary] = {}

var winner: int = DRAW
var end_reason: String = ""

## Brief 026, random scenarios (RandomSetup): the parts rolled or chosen so
## far (RandomParts.empty()), a note per part for the briefing (a victory
## condition rolled again), and which players have confirmed them.
var parts: Dictionary = {}
var part_notes: Dictionary = {}
var confirmed: Array[bool] = [false, false]
## While a Roll button's rolls are under way: the part being rolled ("all"
## for every part), "" otherwise.
var rolling: String = ""
## The player who won the zone roll-off, -1 before.
var zone_winner: int = -1
## Objective markers (Take and Hold): where each placed one is; how many were
## dropped (no legal spot); the player who places first.
var markers: Array[Vector3] = []
var markers_dropped: int = 0
var marker_first: int = -1
## Tunnel markers (Tunnels): each player's own, and whether it is placed.
var tunnels: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var tunnel_placed: Array[bool] = [false, false]
## Splitting the warband (ReserveRules): whether each player has set their
## groups; the warband entries still off the table as reinforcements; those
## of them that may only come in from turn 2 (Chance Encounter); those that
## never came in (Tunnels: Out of Action at the end of turn 3).
var groups_set: Array[bool] = [false, false]
var reserves: Array[Array] = [[], []]
var wave_two: Array[Array] = [[], []]
var collapsed: Array[Array] = [[], []]
## The turn in which each player ended their turn with reinforcements left (0: none).
var held_turn: Array[int] = [0, 0]
## The game-length D6 (0 until rolled).
var end_roll: int = 0


func _init(p_scenario: Scenario = null, p_warbands: Array[Warband] = []) -> void:
	scenario = p_scenario
	warbands = p_warbands


func is_finished() -> bool:
	return phase == Phase.FINISHED


func is_deploying() -> bool:
	return phase == Phase.DEPLOYMENT


## What the VP source `id` keeps (made on first use).
func scratch_of(id: StringName) -> Dictionary:
	if not scratch.has(id):
		scratch[id] = {}
	return scratch[id]


func deed_done(id: StringName, player: int) -> bool:
	return deeds.has(id) and bool(deeds[id][player])


## The entries of the stage under way for `player`.
func stage_entries(player: int) -> Array:
	return late[player] if late_stage else to_place[player]


func copy() -> MatchState:
	var result: MatchState = MatchState.new(scenario, warbands)
	result.map = map
	result.objective_pieces = objective_pieces
	result.phase = phase
	result.zones = zones.duplicate()
	result.to_place = [to_place[0].duplicate(), to_place[1].duplicate()]
	result.late = [late[0].duplicate(), late[1].duplicate()]
	result.late_stage = late_stage
	result.last_placer = last_placer
	result.placed = placed.duplicate(true)
	result.end_step = end_step
	result.morale_queue = morale_queue.duplicate()
	result.vp = vp.duplicate()
	result.vp_log = vp_log.duplicate(true)
	result.deeds = deeds.duplicate(true)
	result.scratch = scratch.duplicate(true)
	result.winner = winner
	result.end_reason = end_reason
	result.parts = parts.duplicate(true)
	result.part_notes = part_notes.duplicate()
	result.confirmed = confirmed.duplicate()
	result.rolling = rolling
	result.zone_winner = zone_winner
	result.markers = markers.duplicate()
	result.markers_dropped = markers_dropped
	result.marker_first = marker_first
	result.tunnels = tunnels.duplicate()
	result.tunnel_placed = tunnel_placed.duplicate()
	result.groups_set = groups_set.duplicate()
	result.reserves = [reserves[0].duplicate(), reserves[1].duplicate()]
	result.wave_two = [wave_two[0].duplicate(), wave_two[1].duplicate()]
	result.collapsed = [collapsed[0].duplicate(), collapsed[1].duplicate()]
	result.held_turn = held_turn.duplicate()
	result.end_roll = end_roll
	return result


## Brief 026: the state the hash covers beyond the basics (StateHash).
func hash_data() -> Dictionary:
	var deeds_done: Dictionary = {}
	for id: StringName in deeds:
		deeds_done[String(id)] = deeds[id].duplicate()
	return {
		"scenario": scenario.name if scenario != null else "", "parts": parts.duplicate(true), "confirmed": confirmed.duplicate(),
		"rolling": rolling, "zone_winner": zone_winner, "markers": markers.map(func(p: Vector3) -> Array: return DataReader.vec3(p)),
		"dropped": markers_dropped, "marker_first": marker_first,
		"tunnels": tunnels.map(func(p: Vector3) -> Array: return DataReader.vec3(p)), "tunnel_placed": tunnel_placed.duplicate(),
		"groups_set": groups_set.duplicate(), "reserves": str(reserves), "wave_two": str(wave_two), "collapsed": str(collapsed),
		"held": held_turn.duplicate(), "end_roll": end_roll, "deeds": deeds_done, "late_list": str(late),
	}
