class_name Deployables
extends RefCounted
## Battlekit set up on the table as a piece of its own (DEPLOYABLE; brief
## 023, ruling 8; docs/rules/new-antioch.md, Field Shrine):
## - after a model carrying such an item is deployed, its player may set the
##   piece up anywhere wholly within their own deployment zone (a
##   PLACE_DEPLOYABLE decision, PlaceDeployableCommand); the model then no
##   longer carries it;
## - on the table the piece is a ModelState with `deployable` set: a 40 mm
##   round piece that blocks movement and sight up to its height like a
##   model. Enemies may shoot, charge and fight it as if it were an enemy
##   model. It has no armour, is never Down, never gives cover and never
##   rolls or attacks; it never activates and counts as no model (morale,
##   objectives, who chooses first). Any hit, or a blast, removes it.
## - Site of Worship: each piece on the table adds to its player's standing
##   models for morale, as its item's abilities say (morale_bonus()).

## The base of a deployed piece, in mm.
const BASE_MM: int = 40


## The deployable items `model` carries, by id, in order.
static func carried(state: GameState, model: ModelState) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in model.equipment:
		var item: Weapon = state.rules.items.get_item(id)
		if item != null and is_deployable(item):
			result.append(id)
	return result


static func is_deployable(item: Weapon) -> bool:
	for entry: KeywordEntry in item.keywords:
		if entry.keyword.deploys_as_piece():
			return true
	return false


## After `model` was deployed: asks its player where its first deployable
## item goes. Returns whether it asked.
static func offer(state: GameState, model: ModelState, events: Array[GameEvent]) -> bool:
	var items: Array[StringName] = carried(state, model)
	if items.is_empty():
		return false
	var item: Weapon = state.rules.items.get_item(items[0])
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.PLACE_DEPLOYABLE, model.player,
		"Set up the %s of model %d wholly within your zone, or skip it." % [item.name, model.id]
	)
	decision.model_id = model.id
	decision.action_id = items[0]
	TurnFlow.ask(state, decision, events)
	return true


## Why `player` may not set the piece up at `position` now, or "" (`skip`: not at all).
static func place_error(state: GameState, player: int, position: Vector3, skip: bool) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.PLACE_DEPLOYABLE, player)
	if error != "" or skip:
		return error
	var m: MatchState = state.match_state
	if m != null and m.zones[player] >= 0:
		var zone: DeploymentZone = m.scenario.zones[m.zones[player]]
		if not zone.contains_base(Vector2(position.x, position.z), BaseSizes.radius_inches(BASE_MM)):
			return "It must be set up wholly within your deployment zone (%s)." % zone.name
	return _placement(player, position).validate(state)


## Answers PLACE_DEPLOYABLE (already checked), then deployment goes on.
static func place(state: GameState, player: int, position: Vector3, skip: bool, events: Array[GameEvent]) -> void:
	var decision: PendingDecision = state.pending
	state.pending = null
	var carrier: ModelState = state.get_model(decision.model_id)
	var item_id: StringName = decision.action_id
	if not skip:
		var command: PlaceModelCommand = _placement(player, position)
		command.validate(state)
		command.apply(state)
		var piece: ModelState = state.get_model(command.placed_model_id)
		piece.deployable = item_id
		# From now on the model no longer carries it.
		carrier.equipment.erase(item_id)
		events.append(GameEvent.new(GameEvent.Kind.DEPLOYABLE_PLACED, player, piece.id, {
			"item": item_id, "carrier_id": carrier.id, "at": position,
		}))
	Deployment.after_placing(state, player, events)


static func _placement(player: int, position: Vector3) -> PlaceModelCommand:
	var profile: Profile = Profile.new(0.0, 0, 0, 0, [] as Array[StringName], [] as Array[StringName], [] as Array[KeywordEntry])
	return PlaceModelCommand.new(player, position, BASE_MM, 0.0, profile)


## Tear it Down!: `piece` is removed from the game (no injury roll).
static func remove(state: GameState, piece: ModelState, events: Array[GameEvent], why: String) -> void:
	piece.out_of_action = true
	events.append(GameEvent.new(GameEvent.Kind.DEPLOYABLE_REMOVED, piece.player, piece.id, {"item": piece.deployable, "reason": why}))


## The extra standing models `player`'s deployed pieces count as for morale
## (Site of Worship: 3 each, at most 9).
static func morale_bonus(state: GameState, player: int) -> int:
	var total: int = 0
	var cap: int = -1
	for piece: ModelState in state.models_on_table():
		if piece.player != player or not piece.is_deployable():
			continue
		var item: Weapon = state.rules.items.get_item(piece.deployable)
		if item == null:
			continue
		for ability: Ability in item.abilities:
			total += ability.morale_bonus()
			if ability.morale_bonus_cap() >= 0:
				cap = ability.morale_bonus_cap() if cap < 0 else mini(cap, ability.morale_bonus_cap())
	return mini(total, cap) if cap >= 0 else total
