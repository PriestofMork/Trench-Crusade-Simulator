class_name Profile
extends RefCounted
## A model's characteristics and equipment (ruling 1 of brief 009): Movement
## in inches; Ranged and Melee, the plus or minus dice on its ranged and
## melee attack rolls; Armour, taken off the total of injury rolls against
## it (at most 3, see ArmourModifier); and its weapons, by id.

## Hands for melee weapons, and separately for ranged weapons.
const HANDS: int = 2

var movement: float = 6.0
var ranged: int = 0
var melee: int = 0
var armour: int = 0
var weapons: Array[StringName] = []


func _init(
	p_movement: float = 6.0, p_ranged: int = 0, p_melee: int = 0, p_armour: int = 0, p_weapons: Array[StringName] = []
) -> void:
	movement = p_movement
	ranged = p_ranged
	melee = p_melee
	armour = p_armour
	weapons = p_weapons.duplicate()


## A profile from table data: "profile" {"movement", "ranged", "melee",
## "armour"} and "weapons" [ids]. Missing fields are refused: null, with the
## reason (naming `source`) added to `errors`.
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
	return Profile.new(float(fields["movement"]), int(fields["ranged"]), int(fields["melee"]), int(fields["armour"]), ids)


## Why this profile cannot be a model's, or "": no negative Movement or
## Armour, every weapon known, and its melee weapons, and separately its
## ranged weapons, taking at most two hands (docs/rules/keywords.md, "Hands";
## the simple check of ruling 8 of brief 009).
func error(catalog: WeaponCatalog) -> String:
	if movement < 0.0:
		return "Movement must not be negative, got %s." % movement
	if armour < 0:
		return "Armour must not be negative, got %d." % armour
	var hands: Dictionary[Weapon.Kind, int] = {Weapon.Kind.RANGED: 0, Weapon.Kind.MELEE: 0}
	for id: StringName in weapons:
		var weapon: Weapon = catalog.get_weapon(id)
		if weapon == null:
			return "Unknown weapon '%s'." % id
		hands[weapon.kind] += weapon.hands
	if hands[Weapon.Kind.MELEE] > HANDS:
		return "Its melee weapons take %d hands; a model has %d." % [hands[Weapon.Kind.MELEE], HANDS]
	if hands[Weapon.Kind.RANGED] > HANDS:
		return "Its ranged weapons take %d hands; a model has %d." % [hands[Weapon.Kind.RANGED], HANDS]
	return ""
