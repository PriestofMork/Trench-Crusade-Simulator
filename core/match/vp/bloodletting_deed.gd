class_name BloodlettingDeed
extends GloriousDeed
## Bloodletting: an attack by a friendly model places the sixth blood marker
## on an enemy model ("markers", default 6): its injury result, or a keyword
## of its weapon placing one more (FIRE, GAS, SHRAPNEL). Not through a fall
## the attack caused.

var markers: int = Markers.CAP


func _init() -> void:
	label = "Bloodletting"
	meaning = "An attack places the sixth blood marker on an enemy model."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	super(settings, source, errors)
	markers = int_setting(settings, "markers", markers, 1, source, errors)


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.INJURY_APPLIED and event.kind != GameEvent.Kind.MARKERS_GAINED:
		return
	if event.data.get(Cause.VIA_FALL, false) or not event.data.has("blood_before"):
		return
	if event.kind == GameEvent.Kind.MARKERS_GAINED and event.data.get("marker", &"") != Markers.BLOOD:
		return
	if int(event.data["blood_before"]) >= markers or int(event.data.get("blood_after", 0)) < markers:
		return
	var pair: Array[ModelState] = enemies_of(state, event)
	if pair.is_empty():
		return
	complete(match_state, pair[0].player, "Model %d's attack placed the sixth blood marker on model %d." % [pair[0].id, pair[1].id], events)
