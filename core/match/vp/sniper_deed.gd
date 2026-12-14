class_name SniperDeed
extends GloriousDeed
## Sniper: a friendly model takes an enemy ELITE model Out of Action with a
## ranged attack whose attack roll had both the long range and the cover
## modifier. Settings: "keyword" (default "ELITE"), "modifiers" (the roll
## modifier sources needed, default ["long_range", "cover"]). Out of Action
## through a fall the attack caused does not count (it was not the attack).

var keyword: String = "ELITE"
var modifiers: Array[StringName] = [&"long_range", &"cover"]


func _init() -> void:
	label = "Sniper"
	meaning = "Take an enemy ELITE model Out of Action with a ranged attack at long range against a target in cover."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	super(settings, source, errors)
	keyword = LoadoutRule.normalised(String(settings.get("keyword", keyword)))
	if settings.has("modifiers"):
		modifiers.clear()
		for each: Variant in settings["modifiers"]:
			modifiers.append(StringName(String(each)))


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.MODEL_OUT_OF_ACTION or event.data.get(Cause.VIA_FALL, false):
		return
	if event.data.get(Cause.ATTACK_KIND, &"") != Attacks.RANGED:
		return
	var pair: Array[ModelState] = enemies_of(state, event)
	if pair.is_empty():
		return
	var target: ModelState = pair[1]
	if keyword != "" and (target.unit == null or not target.unit.tags().has(keyword)):
		return
	var applied: Array = event.data.get(Cause.ATTACK_MODIFIERS, [])
	for needed: StringName in modifiers:
		if not applied.has(needed):
			return
	complete(match_state, pair[0].player, "Model %d took %smodel %d Out of Action at long range in cover." % [
		pair[0].id, keyword + " " if keyword != "" else "", target.id
	], events)
