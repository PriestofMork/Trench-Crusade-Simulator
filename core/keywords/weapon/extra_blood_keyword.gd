class_name ExtraBloodKeyword
extends Keyword
## FIRE, GAS and SHRAPNEL (ruling 10 of brief 010): after the injury roll of a
## hit with the weapon, one extra blood marker on the target, even when the
## injury roll itself placed none (a total of 1 or less), unless the target
## went Out of Action. Each is a keyword of its own (FireKeyword and so on)
## with this effect for now; a target with NEGATE of one ignores that one.


func install(rules: Ruleset) -> void:
	add_reaction(rules)


func react(state: GameState, result: RollResult, _value: Variant, events: Array[GameEvent]) -> void:
	if result.request.kind != RollRequest.Kind.INJURY:
		return
	var target: ModelState = state.get_model(result.request.target_id)
	if target == null or not target.on_table():
		return
	var before: int = target.marker_count(Markers.BLOOD)
	target.set_markers(Markers.BLOOD, before + 1)
	var gained: int = target.marker_count(Markers.BLOOD) - before
	var reason: String = "%s: one more blood marker" % label
	if gained == 0:
		reason += " (at the cap of %d)" % Markers.CAP
	var data: Dictionary = {
		"marker": Markers.BLOOD, "count": gained, "reason": reason, "keyword": id,
		"blood_before": before, "blood_after": target.marker_count(Markers.BLOOD),
	}
	data.merge(Cause.of_request(result.request))
	events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, target.player, target.id, data))
