class_name SuicidalBraveryDeed
extends GloriousDeed
## Suicidal Bravery: one friendly model charges two enemy models with the
## same charge move (CHARGED: every enemy within 1" where the charge ended,
## ruling 8 of brief 007).

var models: int = 2


func _init() -> void:
	label = "Suicidal Bravery"
	meaning = "One model charges two enemy models with the same charge move."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	super(settings, source, errors)
	models = int_setting(settings, "models", models, 1, source, errors)


func observe(_state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.CHARGED:
		return
	var charged: Array = event.data.get("charged", [])
	if charged.size() >= models:
		complete(match_state, event.player, "Model %d charged %d enemy models at once." % [event.model_id, charged.size()], events)
