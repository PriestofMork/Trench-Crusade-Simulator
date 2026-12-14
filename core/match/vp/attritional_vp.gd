class_name AttritionalVp
extends VpSource
## Attritional Battle (brief 026, ruling 6; docs/rules/random-scenarios.md):
## each enemy model taken Out of Action scores its full cost from its
## warband, kit and upgrades included (WarbandCheck: the Legionnaire upgrade
## too): its ducats ÷ 10 and its glory ÷ 3, each rounded up, added together.
## Reinforcements that never came in (Tunnels) count as Out of Action.
## Settings: "ducats_per_vp" (10), "glory_per_vp" (3).

var ducats_per_vp: int = 10
var glory_per_vp: int = 3


func _init() -> void:
	label = "Attrition"
	meaning = "VP for every enemy model taken Out of Action: its ducats ÷ 10 and glory ÷ 3, rounded up."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	ducats_per_vp = int_setting(settings, "ducats_per_vp", ducats_per_vp, 1, source, errors)
	glory_per_vp = int_setting(settings, "glory_per_vp", glory_per_vp, 1, source, errors)


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind == GameEvent.Kind.MODEL_OUT_OF_ACTION:
		if not match_state.placed.has(event.model_id):
			return
		var where: Array = match_state.placed[event.model_id]
		_score(state, match_state, int(where[0]), int(where[1]), "Model %d" % event.model_id, events)
	elif event.kind == GameEvent.Kind.RESERVES_COLLAPSED:
		for entry: Variant in event.data.get("entries", []):
			_score(state, match_state, event.player, int(entry), "Lost in the tunnel", events)


func _score(state: GameState, match_state: MatchState, owner: int, entry: int, what: String, events: Array[GameEvent]) -> void:
	var amount: int = vp_for(state, match_state.warbands[owner], entry)
	if amount > 0:
		MatchFlow.award(state, 1 - owner, amount, id, "%s: %s Out of Action" % [what, match_state.warbands[owner].entries[entry].name], events)


## What taking entry `entry` of `warband` Out of Action is worth.
func vp_for(state: GameState, warband: Warband, entry: int) -> int:
	var check: WarbandCheck = WarbandCheck.run(warband, state.rules.units, state.rules.items)
	var model: WarbandCheck.ModelCheck = check.models[entry]
	return vp_of(model.ducats, model.glory, ducats_per_vp, glory_per_vp)


## Ducats ÷ `per_ducat` and glory ÷ `per_glory`, each rounded up, added.
static func vp_of(ducats: int, glory: int, per_ducat: int = 10, per_glory: int = 3) -> int:
	return ceili(float(ducats) / per_ducat) + ceili(float(glory) / per_glory)
