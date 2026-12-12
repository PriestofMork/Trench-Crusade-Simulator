class_name Profile
extends RefCounted
## A model's characteristics and equipment (ruling 1 of brief 009, brief
## 010): Movement in inches; Ranged and Melee, the plus or minus dice on its
## ranged and melee attack rolls; Armour, its own (its unit's), before items
## (ModelState.total_armour()); its melee and ranged hands (2 each unless
## the profile says otherwise); its weapons and equipment (armour, shields
## and other items), by id; its model keywords (KeywordRegistry); and since
## brief 011 the unit it comes from and its abilities. Unit.profile() builds
## one from a unit and its items; tests may build one directly.

## Hands for melee weapons, and separately for ranged weapons, unless the
## profile says otherwise.
const HANDS: int = 2

var movement: float = 6.0
var ranged: int = 0
var melee: int = 0
var armour: int = 0
var weapons: Array[StringName] = []
var melee_hands: int = HANDS
var ranged_hands: int = HANDS
var equipment: Array[StringName] = []
var keywords: Array[KeywordEntry] = []
## The unit it comes from (brief 011), or null for one built directly.
var unit: Unit = null
var abilities: Array[Ability] = []


func _init(
	p_movement: float = 6.0, p_ranged: int = 0, p_melee: int = 0, p_armour: int = 0, p_weapons: Array[StringName] = [],
	p_equipment: Array[StringName] = [], p_keywords: Array[KeywordEntry] = [], p_melee_hands: int = HANDS,
	p_ranged_hands: int = HANDS
) -> void:
	movement = p_movement
	ranged = p_ranged
	melee = p_melee
	armour = p_armour
	weapons = p_weapons.duplicate()
	equipment = p_equipment.duplicate()
	keywords = p_keywords.duplicate()
	melee_hands = p_melee_hands
	ranged_hands = p_ranged_hands


func copy() -> Profile:
	var result: Profile = Profile.new(movement, ranged, melee, armour, weapons, equipment, keywords, melee_hands, ranged_hands)
	result.unit = unit
	result.abilities = abilities.duplicate()
	return result


## Why this profile cannot be a model's, or "": no negative Movement, Armour
## or hands, every weapon and item known and of the right sort (weapons in
## "weapons", other items in "equipment"), at most one armour item (ruling 4
## of brief 011), no more of a keyword's items than it allows (HEAVY: one),
## and its items fitting its hands (Hands).
func error(catalog: ItemCatalog) -> String:
	if movement < 0.0:
		return "Movement must not be negative, got %s." % movement
	if armour < 0:
		return "Armour must not be negative, got %d." % armour
	if melee_hands < 0 or ranged_hands < 0:
		return "Hands must not be negative."
	var model: ModelState = ModelState.new(-1, 0, Vector3.ZERO, 32)
	model.set_profile(self)
	var items: Array[Weapon] = []
	for id: StringName in weapons:
		if ItemCatalog.is_rules_item(id):
			# Used instead of its other weapons (the Shovel; brief 023): no hand, no limit.
			continue
		var weapon: Weapon = catalog.get_item(id)
		if weapon == null:
			return "Unknown item '%s'." % id
		if weapon.is_equipment():
			return "'%s' is equipment: list it under \"equipment\", not \"weapons\"." % id
		if unit != null and unit.pre_equipped.has(id) and Abilities.built_in_weapons_take_no_hands(model):
			# Brief 024 (Assault Beast): the unit's own weapons take no hands.
			continue
		items.append(weapon)
	for id: StringName in equipment:
		var item: Weapon = catalog.get_item(id)
		if item == null:
			return "Unknown item '%s'." % id
		if not item.is_equipment():
			return "'%s' is a weapon: list it under \"weapons\", not \"equipment\"." % id
		items.append(item)
	var armour_items: PackedStringArray = PackedStringArray()
	for item: Weapon in items:
		if item.kind == Weapon.Kind.ARMOUR:
			armour_items.append(item.name)
	if armour_items.size() > 1:
		return "A model wears at most one armour item, not %s." % " and ".join(armour_items)
	var shields: PackedStringArray = PackedStringArray()
	for item: Weapon in items:
		if item.has_kind(Weapon.Kind.SHIELD):
			shields.append(item.name)
	if shields.size() > 1:
		return "A model carries at most one shield, not %s." % " and ".join(shields)
	var counts: Dictionary[StringName, int] = {}
	for item: Weapon in items:
		for entry: KeywordEntry in Keywords.active(item, [model]):
			var limit: int = entry.keyword.max_per_model()
			if limit <= 0:
				continue
			counts[entry.id()] = counts.get(entry.id(), 0) + 1
			if counts[entry.id()] > limit:
				return "A model may carry at most %d %s item%s." % [limit, entry.keyword.label.to_upper(), "" if limit == 1 else "s"]
	return Hands.error(items, model)
