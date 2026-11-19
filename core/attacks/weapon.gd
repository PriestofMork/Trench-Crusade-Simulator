class_name Weapon
extends RefCounted
## One item a model carries, as data (data/weapons/<id>.json and
## data/equipment/<id>.json; ruling 2 of brief 009, brief 010): a name, its
## kind (ranged, melee, grenade, or equipment such as a shield), how many
## hands it takes, its range in inches (ranged weapons and grenades), optional
## attack and injury dice modifiers, how many Shoot actions it gives per
## activation, and its keywords (KeywordRegistry; unknown ones are refused).

enum Kind { RANGED, MELEE, GRENADE, EQUIPMENT }

const KINDS: Dictionary[String, Kind] = {
	"ranged": Kind.RANGED, "melee": Kind.MELEE, "grenade": Kind.GRENADE, "equipment": Kind.EQUIPMENT,
}

var id: StringName
var name: String
var kind: Kind
## 1 or 2 for weapons; 0 for grenades (ruling 18 of brief 010) and for
## equipment, whose keywords say what it takes (HELD).
var hands: int = 1
## Inches; 0 for melee weapons and equipment.
var range_inches: float = 0.0
## Plus or minus dice on the attack's success roll.
var attack_dice: int = 0
## Plus or minus dice on the injury roll of a hit.
var injury_dice: int = 0
## Shoot actions per activation with this weapon (ruling 22 of brief 010:
## 2 gives a second Shoot, with this weapon only).
var shoot_actions: int = 1
var keywords: Array[KeywordEntry] = []


static func kind_name(p_kind: int) -> String:
	for key: String in KINDS:
		if KINDS[key] == p_kind:
			return key
	return "?"


## Whether it is used with the Shoot action: a ranged weapon or a grenade.
func is_ranged() -> bool:
	return kind == Kind.RANGED or kind == Kind.GRENADE


func is_melee() -> bool:
	return kind == Kind.MELEE


func is_equipment() -> bool:
	return kind == Kind.EQUIPMENT


func keyword_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for entry: KeywordEntry in keywords:
		result.append(entry.id())
	return result


func has_keyword(keyword_id: StringName) -> bool:
	return keyword_ids().has(keyword_id)


## "Bolt Carbine: ranged, 2 hands, 22", +1 attack, Armour Piercing".
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(kind_name(kind))
	if kind != Kind.GRENADE and kind != Kind.EQUIPMENT:
		parts.append("%d hand%s" % [hands, "" if hands == 1 else "s"])
	if is_ranged():
		parts.append(range_text())
	if attack_dice != 0:
		parts.append("%+d attack" % attack_dice)
	if injury_dice != 0:
		parts.append("%+d injury" % injury_dice)
	if shoot_actions > 1:
		parts.append("%d Shoot actions" % shoot_actions)
	for entry: KeywordEntry in keywords:
		parts.append(entry.text())
	return "%s: %s" % [name, ", ".join(parts)]


## The range as shown: 10", 7.5".
func range_text() -> String:
	var rounded: float = snappedf(range_inches, 0.1)
	return ("%d\"" % int(rounded)) if is_equal_approx(rounded, roundf(rounded)) else ("%.1f\"" % rounded)


## An item from its data, or null with the reason the data is refused added
## to `errors`. `source` names the file for the message.
static func parse(p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray) -> Weapon:
	var weapon: Weapon = Weapon.new()
	weapon.id = p_id
	for key: String in ["name", "kind"]:
		if not data.has(key):
			errors.append("%s: weapon '%s' has no \"%s\"." % [source, p_id, key])
			return null
	weapon.name = String(data["name"])
	var kind_text: String = String(data["kind"])
	if not KINDS.has(kind_text):
		errors.append("%s: weapon '%s' has kind \"%s\"; it must be ranged, melee, grenade or equipment." % [source, p_id, kind_text])
		return null
	weapon.kind = KINDS[kind_text]
	var handed: bool = weapon.kind == Kind.RANGED or weapon.kind == Kind.MELEE
	if handed:
		if not data.has("hands"):
			errors.append("%s: weapon '%s' has no \"hands\"." % [source, p_id])
			return null
		weapon.hands = int(data["hands"])
		if weapon.hands != 1 and weapon.hands != 2:
			errors.append("%s: weapon '%s' takes %d hands; it must be 1 or 2." % [source, p_id, weapon.hands])
			return null
	else:
		if data.has("hands"):
			errors.append("%s: %s '%s' has \"hands\"; grenades take none and equipment's keywords say what it takes." % [source, kind_text, p_id])
			return null
		weapon.hands = 0
	if weapon.is_ranged():
		if not data.has("range"):
			errors.append("%s: %s weapon '%s' has no \"range\"." % [source, kind_text, p_id])
			return null
		weapon.range_inches = float(data["range"])
		if weapon.range_inches <= 0.0:
			errors.append("%s: weapon '%s' has range %s; it must be more than 0." % [source, p_id, str(data["range"])])
			return null
	elif data.has("range"):
		errors.append("%s: %s '%s' has a \"range\"." % [source, kind_text, p_id])
		return null
	weapon.attack_dice = int(data.get("attack_dice", 0))
	weapon.injury_dice = int(data.get("injury_dice", 0))
	weapon.shoot_actions = int(data.get("shoot_actions", 1))
	if weapon.shoot_actions < 1 or (weapon.shoot_actions > 1 and not weapon.is_ranged()):
		errors.append("%s: weapon '%s' has \"shoot_actions\" %s; it must be 1, or more for a ranged weapon." % [source, p_id, str(data.get("shoot_actions"))])
		return null
	var keyword_errors: PackedStringArray = PackedStringArray()
	weapon.keywords = KeywordRegistry.standard().parse(
		data.get("keywords", []), Keyword.Holder.ITEM, weapon.kind, "%s: weapon '%s'" % [source, p_id], keyword_errors
	)
	if not keyword_errors.is_empty():
		errors.append_array(keyword_errors)
		return null
	return weapon
