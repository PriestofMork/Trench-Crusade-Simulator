class_name SurveyTheLandAbility
extends Ability
## Survey the Land (Binoculars; brief 023): an enemy INFILTRATOR may not be
## deployed within 16" (edge to edge) of a model with this, unless it is
## wholly inside its own deployment zone.

const RANGE: float = 16.0


func _init() -> void:
	super(&"survey_the_land", "Survey the Land", "Enemy INFILTRATORS cannot deploy within 16\" of this model, except in their own deployment zone.")


func late_placement_error(state: GameState, holder: ModelState, player: int, position: Vector3, base_mm: int) -> String:
	var radius: float = BaseSizes.radius_inches(base_mm)
	var m: MatchState = state.match_state
	if m != null and m.zones[player] >= 0:
		if m.scenario.zones[m.zones[player]].contains_base(Vector2(position.x, position.z), radius):
			return ""
	var gap: float = MeleeZone.cylinder_gap(
		position, radius, BaseSizes.height_inches(base_mm), holder.position, holder.base_radius_inches(), holder.height_inches()
	)
	if Within.inches(gap, RANGE):
		return "Survey the Land: %.1f\" from enemy model %d; an Infiltrator must be more than 16\" away outside its own zone." % [gap, holder.id]
	return ""
