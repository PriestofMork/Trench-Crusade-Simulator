class_name SkirmisherKeyword
extends Keyword
## SKIRMISHER (ruling 9 of brief 010b; a model keyword): a charge reaction.
## Only while the model is not in melee (and standing: a Down model cannot
## move, docs/rules/markers.md): when it is declared as the target of a
## charge, before the charge D6 is rolled,
## 1. its player rolls a D3 (through the roll pipeline, so in the tray);
## 2. the model may move up to that many inches with the normal Move rules,
##    climbs, jumps and drops with their rolls included: an open move for
##    its player (a nested move, TurnFlow.offer_nested_move()) on the one
##    movement process (MoveExecution), in one or more steps, or none ("Don't
##    move"). It must end more than 1" from every enemy (the move's
##    end-condition setting, EnemyZones.skirmish(): every zone holds, for
##    passing and for ending, as for any Move);
## 3. then the charge goes on (ChargeExecution.after_reaction()): worked out
##    again towards the new position, interposing checked on the new route,
##    and the charger rolls its D6. The charger's declaration stands.
## A roll that stops the move (a failed climb, a fall) ends the move there;
## the SKIRMISHER is not activating, so no activation ends.

## The action id the move is made under (rolls and events name it).
const MOVE_ACTION: StringName = &"skirmisher"


func _init() -> void:
	super(&"skirmisher", "Skirmisher", "Out of melee, when charged: rolls a D3 and may move that far (ending more than 1\" from every enemy) before the charge D6.",
		Value.NONE, Holder.MODEL)


func react_to_charge(state: GameState, model: ModelState, charge: ChargeResolution, _value: Variant, events: Array[GameEvent]) -> bool:
	if model.down or not model.on_table() or MeleeZone.in_melee(state, model):
		return false
	events.append(GameEvent.new(GameEvent.Kind.CHARGE_REACTION, model.player, model.id, {
		"keyword": label, "charger_id": charge.model_id,
	}))
	var request: RollRequest = RollRequest.d3(model.player, model.id, charge.model_id, MOVE_ACTION, "%s: D3 move" % label)
	request.on_resolved = _on_d3
	RollPipeline.start(state, request, events)
	return true


## The D3 is rolled: the move is offered to the SKIRMISHER's player.
static func _on_d3(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var model: ModelState = state.get_model(result.request.actor_id)
	_offer(state, model, TurnFlow.movement_budget(state, model, float(result.total)), true, events)


static func _offer(state: GameState, model: ModelState, budget: float, first: bool, events: Array[GameEvent]) -> void:
	var charge: ChargeResolution = state.resolution as ChargeResolution
	var prompt: String = "Skirmisher: model %d may move up to %.1f\"%s before model %d's charge, ending more than 1\" from every enemy." % [
		model.id, budget, "" if first else " more", charge.model_id
	]
	TurnFlow.offer_nested_move(
		state, model, MOVE_ACTION, budget, EnemyZones.skirmish(), _on_step_end, _on_finished,
		"Don't move" if first else "Finish move", prompt, events
	)


## StagedMove.on_end of a step: the charge is what is under way again; the
## move stays open with what is left, unless a roll stopped it.
static func _on_step_end(state: GameState, staged: StagedMove, stopped: bool, events: Array[GameEvent]) -> void:
	state.resolution = staged.parent
	var model: ModelState = state.get_model(staged.model_id)
	if stopped or not model.on_table() or model.down or staged.left() <= TurnFlow.MOVE_EPSILON:
		ChargeExecution.after_reaction(state, events)
		return
	_offer(state, model, staged.left(), false, events)


## The move is finished (Don't move / Finish move): on with the charge.
static func _on_finished(state: GameState, events: Array[GameEvent]) -> void:
	ChargeExecution.after_reaction(state, events)
