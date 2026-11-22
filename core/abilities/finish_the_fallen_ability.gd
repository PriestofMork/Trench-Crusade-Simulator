class_name FinishTheFallenAbility
extends Ability
## Finish the Fallen (Combat Medic; ruling 7 of brief 013): +1 injury die on
## its melee attacks against a Down target that is neither BLACK GRAIL nor
## DEMONIC (its faction or model keywords).

const EXCLUDED: PackedStringArray = ["BLACK GRAIL", "DEMONIC"]


func _init() -> void:
	super(&"finish_the_fallen", "Finish the Fallen", "+1 injury die on its melee attacks against Down targets that are not BLACK GRAIL or DEMONIC.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.MELEE:
		return []
	var target: ModelState = state.get_model(request.target_id)
	if target == null or not target.down:
		return []
	var tags: PackedStringArray = target.unit.tags() if target.unit != null else PackedStringArray()
	for entry: KeywordEntry in target.keywords:
		tags.append(LoadoutRule.normalised(String(entry.id())))
	for tag: String in EXCLUDED:
		if tags.has(tag):
			return []
	return [RollModifier.new(label, 1, false, id)]
