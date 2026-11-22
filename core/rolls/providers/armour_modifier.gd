class_name ArmourModifier
extends RollModifierProvider
## docs/rules/attacks.md, "Injury roll" (ruling 11 of brief 009): the target's
## Armour (its own plus its armour item and shield, ruling 4 of brief 011:
## ModelState.total_armour()) is taken off the total of an injury roll against it, after the dice
## are added up, at most `cap` (3). Keywords of the attack's weapon change the
## Armour it counts as first (Keyword.armour_after(): ARMOUR PIERCING, IGNORE
## ARMOUR; brief 010), each shown as a line of its own ("Armour Piercing:
## Armour 2 → 1") whose total is what it gives back; the cap applies to the
## Armour after them.

var cap: int
var label: String


func _init(p_id: StringName, p_label: String, p_cap: int) -> void:
	id = p_id
	label = p_label
	cap = p_cap


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY:
		return []
	var target: ModelState = state.get_model(request.target_id)
	if target == null:
		return []
	var armour: int = target.total_armour(state.rules.items)
	if armour <= 0:
		return []
	var taken: int = mini(armour, cap)
	var text: String = "%s %d" % [label, armour]
	if taken < armour:
		text += " (at most %d)" % cap
	var result: Array[RollModifier] = [RollModifier.to_total(text, -taken, id)]
	for entry: KeywordEntry in Keywords.of_request(state, request):
		var after: int = entry.keyword.armour_after(armour, entry.value)
		if after == armour:
			continue
		var now_taken: int = mini(after, cap)
		result.append(RollModifier.to_total(
			"%s: %s %d → %d" % [entry.keyword.label, label, armour, after], taken - now_taken, entry.id()
		))
		armour = after
		taken = now_taken
	# The attacker's abilities (Bull's Eye, Liquid Fire: IGNORE ARMOUR on a critical; brief 013).
	var attacker: ModelState = state.get_model(request.actor_id)
	if attacker != null:
		for ability: Ability in attacker.abilities:
			var after: int = ability.armour_after(state, request, attacker, armour)
			if after == armour:
				continue
			var now_taken: int = mini(after, cap)
			result.append(RollModifier.to_total(
				"%s: %s %d → %d" % [ability.label, label, armour, after], taken - now_taken, ability.id
			))
			armour = after
			taken = now_taken
	return result
