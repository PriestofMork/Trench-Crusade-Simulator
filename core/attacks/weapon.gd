class_name Weapon
extends RefCounted
## One weapon as data (data/weapons/<id>.json; ruling 2 of brief 009): a name,
## its kind (ranged or melee), how many hands it takes, its range in inches
## (ranged weapons only), and optional attack and injury dice modifiers.
## `keywords` is read but nothing acts on it yet (keywords come in a later
## brief).

enum Kind { RANGED, MELEE }

const KINDS: Dictionary[String, Kind] = {"ranged": Kind.RANGED, "melee": Kind.MELEE}

var id: StringName
var name: String
var kind: Kind
## 1 or 2.
var hands: int = 1
## Inches; 0 for melee weapons.
var range_inches: float = 0.0
## Plus or minus dice on the attack's success roll.
var attack_dice: int = 0
## Plus or minus dice on the injury roll of a hit.
var injury_dice: int = 0
## Keyword ids (not acted on yet).
var keywords: Array[StringName] = []


func is_ranged() -> bool:
	return kind == Kind.RANGED


func is_melee() -> bool:
	return kind == Kind.MELEE


## "Bolt Carbine: ranged, 2 hands, 22", +1 attack".
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("ranged" if is_ranged() else "melee")
	parts.append("%d hand%s" % [hands, "" if hands == 1 else "s"])
	if is_ranged():
		parts.append(range_text())
	if attack_dice != 0:
		parts.append("%+d attack" % attack_dice)
	if injury_dice != 0:
		parts.append("%+d injury" % injury_dice)
	return "%s: %s" % [name, ", ".join(parts)]


## The range as shown: 10", 7.5".
func range_text() -> String:
	var rounded: float = snappedf(range_inches, 0.1)
	return ("%d\"" % int(rounded)) if is_equal_approx(rounded, roundf(rounded)) else ("%.1f\"" % rounded)


## A weapon from its data, or null with the reason the data is refused added
## to `errors`. `source` names the file for the message.
static func parse(p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray) -> Weapon:
	var weapon: Weapon = Weapon.new()
	weapon.id = p_id
	for key: String in ["name", "kind", "hands"]:
		if not data.has(key):
			errors.append("%s: weapon '%s' has no \"%s\"." % [source, p_id, key])
			return null
	weapon.name = String(data["name"])
	var kind_name: String = String(data["kind"])
	if not KINDS.has(kind_name):
		errors.append("%s: weapon '%s' has kind \"%s\"; it must be ranged or melee." % [source, p_id, kind_name])
		return null
	weapon.kind = KINDS[kind_name]
	weapon.hands = int(data["hands"])
	if weapon.hands != 1 and weapon.hands != 2:
		errors.append("%s: weapon '%s' takes %d hands; it must be 1 or 2." % [source, p_id, weapon.hands])
		return null
	if weapon.is_ranged():
		if not data.has("range"):
			errors.append("%s: ranged weapon '%s' has no \"range\"." % [source, p_id])
			return null
		weapon.range_inches = float(data["range"])
		if weapon.range_inches <= 0.0:
			errors.append("%s: weapon '%s' has range %s; it must be more than 0." % [source, p_id, str(data["range"])])
			return null
	elif data.has("range"):
		errors.append("%s: melee weapon '%s' has a \"range\"." % [source, p_id])
		return null
	weapon.attack_dice = int(data.get("attack_dice", 0))
	weapon.injury_dice = int(data.get("injury_dice", 0))
	for keyword: Variant in data.get("keywords", []):
		weapon.keywords.append(StringName(String(keyword)))
	return weapon
