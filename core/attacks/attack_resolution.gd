class_name AttackResolution
extends Resolution
## A Shoot or Fight action, or one free attack, under way (Attacks). Lives on
## GameState.resolution; undo snapshots copy it. A free attack sits inside a
## Retreat: the Retreat's resolution is kept in `parent` and put back when the
## attack is over. `model_id` is the model whose activation this belongs to
## (the attacker for Shoot and Fight, the retreating model for a free
## attack), so a rule that would end that activation part-way through waits
## for the attack to be over (Resolution).

var attacker_id: int = -1
## The attacker's owner, who rolls the attack and the injury.
var player: int = -1
## The action (shoot, fight), or &"" for a free attack.
var action_id: StringName = &""
## Attacks.RANGED or Attacks.MELEE.
var attack_kind: StringName = &""
var free: bool = false
## The attacks still to make, one weapon slot each (a slot appears once per
## attack it makes: CLEAVE, AUTOMATIC; brief 010). Fight: every melee weapon
## slot that has not attacked, in profile order; Shoot and a free attack: the
## further attacks of the weapon used.
var slots_left: Array[int] = []
## How many attacks have started.
var attacks_made: int = 0
## The slot of the first attack (the main-hand weapon of a Fight), or -1.
## Every attack with another weapon is off-hand (ruling 6 of brief 010).
var main_slot: int = -1
## Whether the attack being made is off-hand.
var off_hand: bool = false
## The attack being made: the weapon slot, the target the player chose, and
## the model it goes against (another one after shooting into melee).
var slot: int = -1
var declared_target_id: int = -1
var target_id: int = -1
## The declared targets of a Shoot's attacks so far, in order (AUTOMATIC:
## all within 6" of each other; brief 013).
var targets: Array[int] = []
## The sources of the modifiers of the attack roll being made (brief 012),
## empty for a hit with no roll.
var attack_modifiers: Array[StringName] = []
## BLAST (brief 014): whether the attack being made is at a point, and the
## point (the target's base centre, a point on the ground, where it
## scattered to, or the attacker's own base after a FUMBLE).
var has_point: bool = false
var point: Vector3 = Vector3.ZERO
## The models of the blast still to roll injury for, in order.
var blast_hits: Array[int] = []
## The model whose injury roll gets the critical die, or -1.
var critical_id: int = -1
## Brief 024: the blast's own target (the declared model on a success, or
## the model the point scattered onto), or -1 (Attacks.PRIMARY).
var primary_id: int = -1
## Brief 024 (Mighty Explosion): the model being blown back goes over a
## ledge at the end of its line, and falls from this point.
var blown_falls: bool = false
var blown_fall_over: Vector3 = Vector3.ZERO
## The resolution this one sits inside (a Retreat), or null.
var parent: Resolution = null
## A free attack: called as done(state, events) once it is over
## (FreeAttackHook).
var done: Callable = Callable()


func copy() -> Resolution:
	var result: AttackResolution = AttackResolution.new()
	copy_into(result)
	result.attacker_id = attacker_id
	result.player = player
	result.action_id = action_id
	result.attack_kind = attack_kind
	result.free = free
	result.slots_left = slots_left.duplicate()
	result.attacks_made = attacks_made
	result.main_slot = main_slot
	result.off_hand = off_hand
	result.slot = slot
	result.declared_target_id = declared_target_id
	result.target_id = target_id
	result.targets = targets.duplicate()
	result.attack_modifiers = attack_modifiers.duplicate()
	result.has_point = has_point
	result.point = point
	result.blast_hits = blast_hits.duplicate()
	result.critical_id = critical_id
	result.primary_id = primary_id
	result.blown_falls = blown_falls
	result.blown_fall_over = blown_fall_over
	result.parent = parent.copy() if parent != null else null
	result.done = done
	return result
