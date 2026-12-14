class_name PendingDecision
extends RefCounted
## What core is waiting for: a choice only a player can make. Core never waits
## on the UI; it records this and resumes when a command answers it. Exactly
## one command type answers each kind, and it is rejected unless it comes from
## `player`.

enum Kind {
	## `player` picks who activates first this turn (ChooseFirstPlayerCommand).
	CHOOSE_FIRST_PLAYER,
	## The players roll off to see who chooses (RollOffCommand).
	ROLL_OFF,
	## Before the dice are rolled: spend something on the roll, such as
	## markers (RollChoiceCommand). See `choice`.
	ROLL_CHOICE,
	## An open move: `model_id` may move up to `budget` inches more, in one or
	## more steps (MoveCommand), or finish it (DeclineMoveCommand). Unlike the
	## others it does not hold the activation up: taking another action or
	## ending the activation finishes it, and what is left is lost.
	MOVE,
	## A charge reached base contact with distance to spare: `player` picks
	## where around the target's base it ends, from `positions`
	## (ChooseContactCommand); `default_index` is first contact.
	CHARGE_CONTACT,
	## A retreating model is in melee with several enemies: `player` (their
	## owner) picks the order of the free attacks, a permutation of
	## `model_ids` (ChooseAttackOrderCommand).
	FREE_ATTACK_ORDER,
	## The next attack of a Fight, or the weapon of a free attack: `player`
	## (the attacker's owner) picks one of `attack_options`, each a weapon
	## slot of `model_id` (x) and a target model id (y) (ChooseAttackCommand).
	ATTACK_CHOICE,
	## Brief 012: `player` (who won the roll-off) picks a deployment zone
	## (ChooseZoneCommand).
	CHOOSE_ZONE,
	## `player` places one of their models still to place (DeployModelCommand).
	DEPLOY,
	## `player`'s warband failed its first morale check: Shaken or flee
	## (MoraleChoiceCommand).
	MORALE_CHOICE,
	## Brief 013: `player` picks one of `options` (ChooseOptionCommand), each a
	## model id (x) and what to do to it (y, the asking rule's own code), shown
	## as `option_labels`; `on_choice(state, option, events)` (static) carries on.
	## For an ability's effect after its roll (Treat, God is With Us!).
	OPTION_CHOICE,
	## Brief 014: a SCATTER blast missed; `player` (the attacker's opponent)
	## moves its point from `scatter_from` exactly `budget` inches across the
	## table, to a spot in sight of it (ScatterCommand). `model_id` is the attacker.
	SCATTER,
	## Brief 023: after model `model_id` was deployed, `player` sets up its
	## deployable item `action_id` (the Field Shrine) or skips it
	## (PlaceDeployableCommand).
	PLACE_DEPLOYABLE,
	## Brief 024, Puppet Master: `player` (the Priest's) moves model
	## `model_id` up to `budget` inches in one straight line, or not at all
	## (LineMoveCommand). `by_id` is the Priest.
	LINE_MOVE,
	## Brief 026: `player` places a marker before deployment
	## (PlaceMarkerCommand): `action_id` is ObjectiveMarkers.OBJECTIVE (Take
	## and Hold) or ObjectiveMarkers.TUNNEL (their own tunnel marker).
	PLACE_MARKER,
	## Brief 026: each player splits their warband into two groups
	## (SetGroupsCommand), either player first; `player` is EITHER_PLAYER.
	SPLIT_WARBAND,
	## Brief 026: `player` places reinforcement `entry` (a warband entry) that
	## they activated (PlaceReserveCommand); `zone`: the zone it comes in at
	## (Fog of War), -1 when its rule needs none.
	PLACE_RESERVE,
}

## Means either player may answer.
const EITHER_PLAYER: int = -1

var kind: Kind
var player: int
var model_id: int = -1
## What the prompt says, without the player's name.
var prompt: String = ""
## ROLL_CHOICE: what is offered.
var choice: RollChoice = null
## MOVE: how far the model may move, inches. SCATTER: how far the point moves.
var budget: float = 0.0
## SCATTER: where the point is before it moves.
var scatter_from: Vector3 = Vector3.ZERO
## MOVE: the action granting the move.
var action_id: StringName = &""
## MOVE: how the move treats enemy 1" zones (a retreat), or null for the normal rule.
var zones: EnemyZones = null
## CHARGE_CONTACT: where the charger may end (base centres, on their floors),
## and the one it ends on if nothing else is chosen.
var positions: Array[Vector3] = []
var default_index: int = 0
## CHARGE_CONTACT: per position, the ids of the enemies (Array[int]) it would
## count as charging.
var charged_ids: Array = []
## FREE_ATTACK_ORDER: the attackers, in id order.
var model_ids: Array[int] = []
## ATTACK_CHOICE: (weapon slot, target id) pairs that may be picked.
var attack_options: Array[Vector2i] = []
## MOVE inside something else (a SKIRMISHER's move before a charge; brief
## 010b): each step's StagedMove takes GameState.resolution (what it is part
## of) as its parent and calls `on_end` instead of keeping the move open
## (MoveExecution.start()); finishing the move without a step, or after one,
## calls `on_finish(state, events)` (TurnFlow.finish_open_move()). Static
## functions, so they are kept across undo and replay. Empty for a normal move.
var on_end: Callable = Callable()
var on_finish: Callable = Callable()
## MOVE: what the button that finishes the move says ("Finish move" if empty).
var finish_label: String = ""
## ROLL_OFF: what the roll-off decides, as on_resolved(state, result, events)
## (a static function, so kept across undo and replay; brief 012: a zone, who
## deploys first). Empty: who chooses the first player of the turn.
var on_roll_off: Callable = Callable()
## OPTION_CHOICE: what may be picked, how each is shown, and what carries on.
var options: Array[Vector2i] = []
var option_labels: PackedStringArray = PackedStringArray()
var on_choice: Callable = Callable()
## LINE_MOVE: the model whose ability asked for it (the Priest), or -1.
var by_id: int = -1
## ATTACK_CHOICE (brief 024, Assault Beast): the player may also stop
## attacking (ChooseAttackCommand with slot -1).
var can_stop: bool = false
## PLACE_RESERVE: the warband entry placed, and its zone (or -1).
var entry: int = -1
var zone: int = -1


func _init(p_kind: Kind, p_player: int, p_prompt: String = "") -> void:
	kind = p_kind
	player = p_player
	prompt = p_prompt


func is_for(p_player: int) -> bool:
	return player == EITHER_PLAYER or player == p_player


## The rejection for a command of `p_player` answering `p_kind`, or "".
static func check(state: GameState, p_kind: Kind, p_player: int) -> String:
	var pending: PendingDecision = state.pending
	if pending == null or pending.kind != p_kind:
		return "Nothing is waiting for that decision."
	if not pending.is_for(p_player):
		return "That decision is player %d's, not player %d's." % [pending.player + 1, p_player + 1]
	return ""
