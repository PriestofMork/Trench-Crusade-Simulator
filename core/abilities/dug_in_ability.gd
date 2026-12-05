class_name DugInAbility
extends Ability
## Dug In (Shovel; brief 023, ruling 7): a model with it that stands on open
## ground (the table or shaped ground, not a terrain piece) when the first
## turn begins has COVER until it moves (ModelState.cover_until_moved). It
## may also fight with the Shovel as a two-handed melee weapon, instead of
## its other melee weapons (a built-in item; Attacks.is_alternative()).

const WEAPON: StringName = &"shovel_as_weapon"


func _init() -> void:
	super(&"dug_in", "Dug In", "COVER until it moves, if it starts the game on open ground. May fight with the Shovel as a 2-handed melee weapon instead of its others.")
	if not ItemCatalog.is_rules_item(WEAPON):
		var errors: PackedStringArray = PackedStringArray()
		var shovel: Weapon = Weapon.parse(WEAPON, {"name": "Shovel (2-handed)", "tags": ["MELEE", "2-HANDED"]}, "Dug In", errors)
		if shovel != null:
			ItemCatalog.add_rules_item(shovel)


func alternative_melee_weapons() -> Array[StringName]:
	return [WEAPON]


func on_game_start(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	var field: HeightField = state.height_field()
	for surface: int in field.surfaces_matching(Vector2(model.position.x, model.position.z), model.position.y):
		if field.surface_piece_id(surface) == -1:
			CoverUntilMoved.give(model, id, label, events)
			return
