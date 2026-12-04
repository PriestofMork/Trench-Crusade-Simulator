class_name DrawnSet
extends RefCounted
## Brief 020b, ruling 2: which of a figure's two sets is drawn. Ranged by
## default; Shoot draws ranged; Charge, Fight and free attacks draw melee; a
## figure in melee shows melee until it has left melee, then ranged again.
## Drawing only: worked out from the events played back, never stored in
## the game state. `melee`: whether the melee set is drawn now.


## After `event` of this figure's model.
static func after_event(melee: bool, event: GameEvent) -> bool:
	match event.kind:
		GameEvent.Kind.ACTION_STARTED:
			var action_id: StringName = StringName(event.data.get("action_id", &""))
			if action_id == &"shoot":
				return false
			if action_id == &"charge" or action_id == &"fight":
				return true
		GameEvent.Kind.CHARGE_DECLARED, GameEvent.Kind.CHARGED, GameEvent.Kind.FREE_ATTACK:
			return true
		GameEvent.Kind.ATTACK_STARTED:
			return StringName(event.data.get(Attacks.ATTACK_KIND, Attacks.RANGED)) == Attacks.MELEE
	return melee


## Once the state is shown: in melee now (`in_melee`), or before (`was`).
static func after_melee(melee: bool, was: bool, in_melee: bool) -> bool:
	if in_melee:
		return true
	if was:
		return false
	return melee
