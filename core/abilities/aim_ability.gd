class_name AimAbility
extends Ability
## Aim (ruling 7 of brief 011): an action, once per activation like every
## action, shown as "Aim". It makes a risky success roll with +2 dice. On a
## success, every ranged attack roll the model makes for the rest of this
## activation gets +2 dice (the tray line "Aim"); the effect lives on
## TurnState.effects, so it ends with the activation and undo snapshots copy
## it. On a failure the activation ends (the roll is risky:
## RiskyFailureReaction).

## The id of its action (the HUD's Aim button).
const ACTION: StringName = &"aim"
## Dice on its own roll and on the ranged attacks after a success.
const DICE: int = 2


## The Aim action: the roll, and on a success the effect.
class Behaviour:
	extends ActionBehaviour
	var ability: AimAbility

	func _init(p_ability: AimAbility) -> void:
		ability = p_ability

	func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], _plan: ActionPlan = null) -> void:
		var request: RollRequest = RollRequest.success(model.player, model.id, action.id, action.risky, action.label)
		request.on_resolved = AimAbility.on_resolved
		RollPipeline.start(state, request, events)


func _init() -> void:
	super(&"aim", "Aim", "Action: a risky success roll at +2 dice. On a success, every ranged attack the model makes for the rest of this activation gets +2 dice.")


func install(rules: Ruleset) -> void:
	var action: ActionDef = ActionDef.new(ACTION, label, false, true, Behaviour.new(self), ActionDef.Melee.ANY)
	action.ability = id
	rules.add_action(action)
	add_modifiers(rules)


func roll_modifiers(state: GameState, request: RollRequest, model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS:
		return []
	var own_roll: bool = request.action_id == ACTION and not request.context.has(Attacks.ATTACK_KIND)
	var aimed_shot: bool = (
		request.context.get(Attacks.ATTACK_KIND, &"") == Attacks.RANGED
		and state.turn.active_model_id == model.id and state.turn.has_effect(id)
	)
	if own_roll or aimed_shot:
		return [RollModifier.new(label, DICE, false, id)]
	return []


## After the Aim roll (static, so undo and replay keep it): on a success
## while the model is still activating, the effect for the rest of it.
static func on_resolved(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var model_id: int = result.request.actor_id
	var effect: StringName = ACTION
	if not result.is_success() or state.turn.active_model_id != model_id or state.turn.has_effect(effect):
		return
	state.turn.effects.append(effect)
	var model: ModelState = state.get_model(model_id)
	events.append(GameEvent.new(GameEvent.Kind.EFFECT_GAINED, model.player, model_id, {
		"effect": effect, "text": "Aim: +%d dice on its ranged attacks this activation" % DICE,
	}))
