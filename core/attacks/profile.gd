class_name Profile
extends RefCounted
## A model's characteristics and equipment (ruling 1 of brief 009, brief
## 010): Movement in inches; Ranged and Melee, the plus or minus dice on its
## ranged and melee attack rolls; Armour, taken off the total of injury rolls
## against it (at most 3, see ArmourModifier); its melee and ranged hands (2
## each unless the profile says otherwise); its weapons and equipment, by id;
## and its model keywords (KeywordRegistry).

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
	return Profile.new(movement, ranged, melee, armour, weapons, equipment, keywords, melee_hands, ranged_hands)


## A profile from table data: "profile" {"movement", "ranged", "melee",
## "armour", optional "melee_hands" and "ranged_hands"}, "weapons" [ids],
## optional "equipment" [ids] and "keywords" (model keywords, as for
## weapons: KeywordRegistry.parse()). Missing fields and unknown keywords
## are refused: null, with the reason (naming `source`) added to `errors`.
static func parse(entry: Dictionary, source: String, errors: PackedStringArray) -> Profile:
	if not entry.has("profile"):
		errors.append("%s has no \"profile\"." % source)
		return null
	var data: Variant = entry["profile"]
	if not data is Dictionary:
		errors.append("%s: \"profile\" must be an object." % source)
		return null
	var fields: Dictionary = data
	for key: String in ["movement", "ranged", "melee", "armour"]:
		if not fields.has(key):
			errors.append("%s: the profile has no \"%s\"." % [source, key])
			return null
	if not entry.has("weapons") or not entry["weapons"] is Array:
		errors.append("%s has no \"weapons\" list." % source)
		return null
	var ids: Array[StringName] = []
	for id: Variant in entry["weapons"]:
		ids.append(StringName(String(id)))
	var items: Array[StringName] = []
	if entry.has("equipment"):
		if not entry["equipment"] is Array:
			errors.append("%s: \"equipment\" must be a list." % source)
			return null
		for id: Variant in entry["equipment"]:
			items.append(StringName(String(id)))
	var keyword_errors: PackedStringArray = PackedStringArray()
	var model_keywords: Array[KeywordEntry] = KeywordRegistry.standard().parse(
		entry.get("keywords", []), Keyword.Holder.MODEL, -1, source, keyword_errors
	)
	if not keyword_errors.is_empty():
		errors.append_array(keyword_errors)
		return null
	return Profile.new(
		float(fields["movement"]), int(fields["ranged"]), int(fields["melee"]), int(fields["armour"]), ids, items,
		model_keywords, int(fields.get("melee_hands", HANDS)), int(fields.get("ranged_hands", HANDS))
	)


## Why this profile cannot be a model's, or "": no negative Movement, Armour
## or hands, every weapon and item known and of the right sort (weapons in
## "weapons", equipment in "equipment"), no more of a keyword's items than it
## allows (HEAVY: one), and its items fitting its hands (Hands).
func error(catalog: WeaponCatalog) -> String:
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
		var weapon: Weapon = catalog.get_weapon(id)
		if weapon == null:
			return "Unknown weapon '%s'." % id
		if weapon.is_equipment():
			return "'%s' is equipment: list it under \"equipment\", not \"weapons\"." % id
		items.append(weapon)
	for id: StringName in equipment:
		var item: Weapon = catalog.get_weapon(id)
		if item == null:
			return "Unknown equipment '%s'." % id
		if not item.is_equipment():
			return "'%s' is a weapon: list it under \"weapons\", not \"equipment\"." % id
		items.append(item)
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
