class_name GameEvent
extends RefCounted
## One thing that happened while a command was applied. Commands return their
## events in order; the game layer plays them back instead of comparing state
## to guess what changed.

enum Kind {
	TURN_STARTED,
	TURN_ENDED,
	FIRST_PLAYER_CHOSEN,
	PLAYER_TO_ACT,
	ACTIVATION_STARTED,
	MODEL_STOOD_UP,
	ACTION_STARTED,
	ROLL_REQUESTED,
	ROLL_CHOICE_MADE,
	ROLL_RESOLVED,
	DECISION_NEEDED,
	MODEL_MOVED,
	MOVE_FINISHED,
	ACTIVATION_ENDED,
	OVERRIDE_APPLIED,
	## A model gained markers from a rule ("marker", "count", "reason").
	MARKERS_GAINED,
	## A model's markers were removed by a rule ("marker", "count", "reason";
	## REGENERATE, brief 010b).
	MARKERS_REMOVED,
	## A rule now applies to the model for the rest of its activation
	## ("effect": its id, "text"; Aim after a successful Aim roll, brief 011).
	EFFECT_GAINED,
	## An injury roll's result was applied ("text", "blood", "down", "out_of_action").
	INJURY_APPLIED,
	MODEL_WENT_DOWN,
	MODEL_OUT_OF_ACTION,
	## A model fell ("from", "to", "height": inches).
	MODEL_FELL,
	## A move reached a roll point and waits for its roll ("roll": label, "at").
	MOVE_ROLL_POINT,
	## A move with rolls in it stopped short of its end ("reason", "at").
	MOVE_STOPPED,
	## A charge was declared ("declared_id", "target_id": the actual target,
	## "interposed": bool, "path", "length", "needed").
	CHARGE_DECLARED,
	## The charge distance is known ("roll", "distance", "length", "reaches").
	CHARGE_DISTANCE,
	## The charge fell short ("target_id", "at", "distance").
	CHARGE_FAILED,
	## The charger is in base contact ("target_id", "charged": Array[int], "at").
	CHARGED,
	## A free melee attack against a retreating model is about to be made
	## ("target_id"; "no_weapon": true when the attacker has no melee weapon
	## and makes none).
	FREE_ATTACK,
	## A Retreat started ("enemies": the ids it is in melee with).
	RETREAT_STARTED,
	## A ledge roll is about to be made ("reason": why, for the tray; "at": the
	## ledge point; "drop"; "distance": from the base edge).
	LEDGE_ROLL,
	## An attack is made ("target_id", "weapon_id", "weapon": its name,
	## "slot", "attack_kind", "off_hand", "free").
	ATTACK_STARTED,
	## The d6 of shooting into melee was rolled ("declared_id", "target_id":
	## the model the attack goes against now, "own": whether that is one of
	## the attacker's own models, "picked_from": how many it was picked from).
	SHOT_INTO_MELEE,
	## An attack misses ("target_id", "reason").
	ATTACK_MISSED,
	## A Shoot or Fight action, or a free attack, is over.
	ATTACKS_FINISHED,
	## An attack hit with no attack roll (FLAMETHROWER; brief 010): data
	## "target_id", "keyword" (its label).
	ATTACK_AUTO_HIT,
	## The rest of a Shoot's attacks are lost: no legal target is left
	## (AUTOMATIC; brief 010): data "lost".
	ATTACKS_LOST,
	## The declared target of a charge reacts to it before the D6 (brief 010b,
	## SKIRMISHER): data "keyword" (its label), "charger_id".
	CHARGE_REACTION,
	## A charge was worked out again after its target moved (SKIRMISHER):
	## data as CHARGE_DECLARED.
	CHARGE_REROUTED,
	## Brief 012, a match. The match is set up ("scenario").
	MATCH_SET_UP,
	## The deployment zones are decided ("zones": per player, "zone": the
	## name of the zone `player` took).
	ZONE_CHOSEN,
	## Who places the next model first, and why ("reason"; "late": the
	## models that deploy last).
	DEPLOYMENT_ORDER,
	## A model was placed in deployment ("entry", "at", "late").
	MODEL_DEPLOYED,
	## Every model is placed: the game starts.
	DEPLOYMENT_FINISHED,
	## A warband makes its morale check ("reason": the tray line, "why",
	## "shaken").
	MORALE_CHECK,
	## Its result ("passed", "was_shaken", "text").
	MORALE_RESULT,
	## The warband chose to be Shaken after a failed morale check.
	WARBAND_SHAKEN,
	## The warband flees (and loses).
	WARBAND_FLED,
	## VP were scored ("amount", "source", "text", "total").
	VP_SCORED,
	## The end-of-turn VP are scored ("turn", "vp": per player).
	TURN_SCORED,
	## A glorious deed was completed ("deed", "label", "text").
	DEED_COMPLETED,
	## The game is over (`player`: the winner, -1 for a draw; "reason", "vp").
	GAME_ENDED,
	## Brief 014. A blast hit around a point ("point", "radius", "weapon",
	## "hit_ids": the models hit, in the order of their injury rolls).
	BLAST_HITS,
	## A missed SCATTER blast moved ("from", "to", "distance", "max").
	SCATTERED,
	## An attack roll of 2 with a FUMBLE item: it hits the attacker ("weapon").
	FUMBLED,
	## Brief 023. A Fireteam partner (`model_id`) joined the activation of "with_id".
	FIRETEAM_JOINED,
	## The player switched to the Fireteam partner `model_id` ("from_id").
	FIRETEAM_SWITCHED,
	## Hold Your Fire!: the opponent's next activation must be "target_id".
	ACTIVATION_FORCED,
	## A terrain piece became MINED ("piece_id").
	MINE_SET,
	## A mine went off against `model_id` ("piece_id").
	MINE_DETONATED,
	## A mine was defused by `model_id` ("piece_id", "automatic").
	MINE_DEFUSED,
	## `model_id` gained COVER until it moves ("ability"), or lost it ("lost": true).
	COVER_CHANGED,
	## A deployed piece (Field Shrine) was set up (`model_id`, "item").
	DEPLOYABLE_PLACED,
	## A deployed piece was removed by a hit or a blast (`model_id`, "item").
	DEPLOYABLE_REMOVED,
	## Brief 024. `model_id` is hidden ("hidden": true) or no longer ("reason").
	HIDDEN_CHANGED,
	## `model_id` was removed from the game, not Out of Action ("reason";
	## Law of Hell). It no longer counts for morale or any VP.
	MODEL_REMOVED,
	## A model's ability did something worth a line in the log ("text",
	## "ability": its label).
	ABILITY_USED,
	## A Puppet Master move is to be made: `model_id` moves up to "distance"
	## inches in a straight line ("by_id": the Priest).
	LINE_MOVE_OFFERED,
	## A model is blown away by an explosion (`model_id`, "distance", "from",
	## "to", "reason"; Mighty Explosion).
	BLOWN_AWAY,
	## Brief 026, random scenarios. A part was rolled or chosen ("part",
	## "id", "name", "by_hand", "note").
	SCENARIO_PART_SET,
	## `player` confirmed the parts (both: the scenario is set, "briefing").
	SCENARIO_CONFIRMED,
	## A marker was placed ("kind": ObjectiveMarkers.OBJECTIVE or TUNNEL, "at").
	MARKER_PLACED,
	## An objective marker could not be placed anywhere and is dropped ("text").
	MARKER_DROPPED,
	## `player` split their warband ("second": the second group's entries).
	GROUPS_SET,
	## `player` activated reinforcement "entry" ("zone": where it comes in, "text").
	RESERVE_ACTIVATED,
	## `player` ended their turn with reinforcements still off the table.
	RESERVES_HELD,
	## `player`'s reinforcements not placed in time are Out of Action
	## ("entries", "text"; Tunnels, end of turn 3).
	RESERVES_COLLAPSED,
	## The game-length D6 ("roll", "ends": whether the game ends now).
	GAME_LENGTH_ROLLED,
}

var kind: Kind
## The player the event is about, or -1.
var player: int = -1
## The model the event is about, or -1.
var model_id: int = -1
## Set on roll events.
var roll: ActiveRoll = null
## Set on ROLL_RESOLVED.
var result: RollResult = null
## Set on DECISION_NEEDED.
var decision: PendingDecision = null
## Anything else, by kind: "turn", "action_id", "reason", "path" (Array[Vector3],
## start first), "kinds" (per path segment, Transitions.Kind), "cost",
## "amount", "modifiers" (Array[RollModifier]), "text".
var data: Dictionary = {}


func _init(p_kind: Kind, p_player: int = -1, p_model_id: int = -1, p_data: Dictionary = {}) -> void:
	kind = p_kind
	player = p_player
	model_id = p_model_id
	data = p_data


func kind_name() -> String:
	return Kind.keys()[kind]


## One line for logs and tests.
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray([kind_name()])
	if player != -1:
		parts.append("player %d" % player)
	if model_id != -1:
		parts.append("model %d" % model_id)
	if decision != null:
		parts.append(PendingDecision.Kind.keys()[decision.kind])
	if result != null:
		parts.append(result.describe())
	if data.has("reason"):
		parts.append(String(data["reason"]))
	return " ".join(parts)


static func kinds(events: Array[GameEvent]) -> Array[Kind]:
	var result_kinds: Array[Kind] = []
	for event: GameEvent in events:
		result_kinds.append(event.kind)
	return result_kinds
