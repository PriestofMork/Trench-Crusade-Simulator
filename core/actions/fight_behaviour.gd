class_name FightBehaviour
extends ActionBehaviour
## Fight (docs/rules/attacks.md, "Fight action"; ruling 8 of brief 009): only
## in melee (ActionDef.melee), not after Shoot (ActionDef.excludes). One
## melee attack with each melee weapon, the player choosing the weapon and
## target of each in turn; the first is the main-hand attack, every further
## one off-hand (-1 die). Attacks carries it out.


func unavailable_reason(state: GameState, model: ModelState, _action: ActionDef) -> String:
	if model.weapon_slots(state.rules.weapons, Weapon.Kind.MELEE).is_empty():
		return "Model %d has no melee weapon." % model.id
	return ""


func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], _plan: ActionPlan = null) -> void:
	Attacks.start_fight(state, model, action, events)
