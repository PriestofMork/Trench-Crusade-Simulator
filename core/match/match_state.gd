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


## The models of `player` still to place (both stages), counted.
func left_to_place(player: int) -> int:
	return to_place[player].size() + late[player].size()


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
	return result
