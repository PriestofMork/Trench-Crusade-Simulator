class_name HarrowingAssaultAbility
extends Ability
## Harrowing Assault (Tartarus Claws): if a melee attack with the Claws takes
## its target Down or Out of Action, the model may move up to 3" once its
## Fight is over (TurnState.harrowing keeps those targets). If that move
## brings it within 1" of another enemy, it may take another Fight action.
## There is no second 3" move after that second Fight.
## (Read: the move comes when the Fight action is over, not between its
## attacks; enemy 1" zones are open for it as for a charge, but it is no
## charge.)

const ACTION: StringName = &"harrowing_move"
const FIGHT: StringName = &"fight"
const MOVE: float = 3.0
## In TurnState.harrowing: the 3" move has been offered.
const MOVED: int = -1


func _init() -> void:
	super(&"harrowing_assault", "Harrowing Assault", "If a melee attack with it takes the target Down or Out of Action, the model may move up to 3\" after the Fight; within 1\" of another enemy then, it may Fight again (no second move).")


func after_melee_attack(state: GameState, attacker: ModelState, attack: AttackResolution) -> void:
	var t: TurnState = state.turn
	if t.active_model_id != attacker.id or t.harrowing.has(MOVED) or attack.free:
		return
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	if weapon == null or not weapon.abilities.has(self):
		return
	var target: ModelState = state.get_model(attack.target_id)
	if target == null or target.player == attacker.player or not (target.down or target.out_of_action):
		return
	if not t.harrowing.has(target.id):
		t.harrowing.append(target.id)


func after_fight(state: GameState, attacker: ModelState, events: Array[GameEvent]) -> bool:
	var t: TurnState = state.turn
	if t.harrowing.is_empty() or t.harrowing.has(MOVED) or attacker.down:
		return false
	t.harrowing.append(MOVED)
	events.append(GameEvent.new(GameEvent.Kind.ABILITY_USED, attacker.player, attacker.id, {
		"ability": id, "text": "%s: it may move up to 3\"" % label,
	}))
	TurnFlow.offer_fixed_move(state, attacker, ACTION, MOVE, events, EnemyZones.charge())
	return true


func allows_repeat(state: GameState, model: ModelState, action: ActionDef) -> bool:
	var t: TurnState = state.turn
	if action.id != FIGHT or not t.harrowing.has(MOVED) or t.actions_used.count(FIGHT) >= 2:
		return false
	for enemy: int in MeleeZone.enemy_ids_within(state, model):
		if not t.harrowing.has(enemy):
			return true
	return false
