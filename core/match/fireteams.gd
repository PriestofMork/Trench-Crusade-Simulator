class_name Fireteams
extends RefCounted
## Fireteams (brief 023, ruling 3; docs/rules/new-antioch.md): up to 2 pairs
## of models per warband, chosen when it is built (Warband.fireteams, by
## model index) and set on the table as pairs of model ids as their models
## are deployed (GameState.fireteams). Activating either model of a pair
## activates both (TurnFlow.begin_activation()); the player acts with them
## in any order, switching after any action, and ending one ends both.

## How many Fireteams a warband may form.
const MAX_TEAMS: int = 2


## The partner of `model_id` in its Fireteam, or -1.
static func partner_of(state: GameState, model_id: int) -> int:
	for pair: Vector2i in state.fireteams:
		if pair.x == model_id:
			return pair.y
		if pair.y == model_id:
			return pair.x
	return -1


## The partner that joins `model`'s activation now: on the table and not yet
## activated this turn; null if there is none.
static func joining_partner(state: GameState, model: ModelState) -> ModelState:
	var partner: ModelState = state.get_model(partner_of(state, model.id))
	if partner == null or not partner.is_fighter() or state.turn.has_activated(partner.id):
		return null
	return partner


## Why `pairs` (model index pairs) are not legal Fireteams for a warband of
## `size` models, or "": at most `allowed` (its faction's; 2 for New
## Antioch), each of 2 different models, each model in at most one.
static func pairs_error(pairs: Array[Vector2i], size: int, allowed: int = MAX_TEAMS) -> String:
	if pairs.size() > allowed:
		if allowed == 0:
			return "This warband's faction forms no Fireteams."
		return "At most %d Fireteams, you have %d." % [allowed, pairs.size()]
	var used: Array[int] = []
	for pair: Vector2i in pairs:
		for index: int in [pair.x, pair.y]:
			if index < 0 or index >= size:
				return "A Fireteam names model %d, which the warband does not have." % (index + 1)
		if pair.x == pair.y:
			return "A Fireteam needs two different models."
		for index: int in [pair.x, pair.y]:
			if used.has(index):
				return "Model %d is in more than one Fireteam." % (index + 1)
			used.append(index)
	return ""


## After `player`'s warband entry `entry` was deployed as `model_id`: the
## Fireteam it forms with an entry already deployed, if any.
static func on_deployed(state: GameState, player: int, entry: int, model_id: int) -> void:
	var m: MatchState = state.match_state
	for pair: Vector2i in m.warbands[player].fireteams:
		var other: int = -1
		if pair.x == entry:
			other = pair.y
		elif pair.y == entry:
			other = pair.x
		if other == -1:
			continue
		for placed_id: int in m.placed:
			var where: Array = m.placed[placed_id]
			if int(where[0]) == player and int(where[1]) == other:
				state.fireteams.append(Vector2i(mini(model_id, placed_id), maxi(model_id, placed_id)))


## Records a hit by `attacker_id` on `target_id` in the joint activation
## under way, and returns whether its partner hit that target earlier in it
## (Concentrated Attack may then be spent on the injury roll).
static func record_hit(state: GameState, attacker_id: int, target_id: int) -> bool:
	var t: TurnState = state.turn
	if not t.team_ids.has(attacker_id):
		return false
	var partner: int = -1
	for id: int in t.team_ids:
		if id != attacker_id:
			partner = id
	var earlier: bool = partner != -1 and (t.team_hits.get(partner, []) as Array).has(target_id)
	if not t.team_hits.has(attacker_id):
		t.team_hits[attacker_id] = []
	if not (t.team_hits[attacker_id] as Array).has(target_id):
		(t.team_hits[attacker_id] as Array).append(target_id)
	return earlier
