class_name Weapon
extends RefCounted
## One item a model carries, as data (data/items/<id>.json, and
## data/private/items/ when present; ruling 2 of brief 009, brief 010,
## ruling 3 of brief 011): a name, its category ("category" in data: ranged weapon,
## melee weapon, grenade, armour, shield or other equipment), how many hands
## it takes, its range in inches (ranged weapons and grenades), its Armour
## (armour and shields), optional attack and injury dice modifiers, how many
## Shoot actions it gives per activation, its keywords (KeywordRegistry;
## unknown ones are refused), and for the warband builder later a cost and
## restrictions (LoadoutRule list; the cost may be empty).
##
## The class keeps its old name (Weapon): every item, armour included, is one.

enum Kind { RANGED, MELEE, GRENADE, EQUIPMENT, ARMOUR, SHIELD }

const KINDS: Dictionary[String, Kind] = {
	"ranged": Kind.RANGED, "melee": Kind.MELEE, "grenade": Kind.GRENADE, "equipment": Kind.EQUIPMENT,
	"armour": Kind.ARMOUR, "shield": Kind.SHIELD,
}
## A shield must have this keyword (ruling 4 of brief 011).
const SHIELD_KEYWORD: StringName = &"held"

var id: StringName
var name: String
var kind: Kind
## 1 or 2 for weapons; 0 for grenades (ruling 18 of brief 010) and for
## equipment, armour and shields, whose keywords say what they take (HELD).
var hands: int = 1
## What an armour item or shield adds to the model's Armour (ruling 4 of
## brief 011); 0 for everything else.
var armour: int = 0
## For the warband builder later: ducats, or null when not given.
var cost: Variant = null
## Who may carry it (ELITE only), checked when a model is placed.
var restrictions: Array[LoadoutRule] = []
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
## Brief 013: abilities the item gives its model (AbilityRegistry; Bull's Eye,
## Treat, Steadfast), model keywords it gives its model (the Troop Flag:
## LEADER, a Gas Mask: NEGATE GAS), and what it has that the game does not
## implement yet (NotImplemented entries, shown greyed, never applied).
var abilities: Array[Ability] = []
var model_keywords: Array[KeywordEntry] = []
var not_implemented: Array[Dictionary] = []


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


## Whether it is no weapon: armour, a shield or other equipment (not a
## weapon slot of its model).
func is_equipment() -> bool:
	return kind == Kind.EQUIPMENT or kind == Kind.ARMOUR or kind == Kind.SHIELD


## Whether it adds to its model's Armour (an armour item or a shield).
func adds_armour() -> bool:
	return kind == Kind.ARMOUR or kind == Kind.SHIELD


func keyword_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for entry: KeywordEntry in keywords:
		result.append(entry.id())
	return result


func has_keyword(keyword_id: StringName) -> bool:
	return keyword_ids().has(keyword_id)


## Why the item cannot be used for attacks yet, or "": a weapon with a
## keyword the game does not implement (BLAST, SCATTER: brief 014). It is
## still carried (hands, HEAVY), just not offered for Shoot or Fight.
func unusable_reason() -> String:
	if is_equipment():
		return ""
	var names: PackedStringArray = PackedStringArray()
	for entry: Dictionary in not_implemented:
		if String(entry.get("kind", "")) == NotImplemented.KEYWORD:
			names.append(String(entry.get("name", entry.get("id", "?"))))
	if names.is_empty():
		return ""
	return "%s cannot be used yet: %s not implemented." % [name, ", ".join(names)]


## "Bolt Carbine: ranged, 2 hands, 22", +1 attack, Armour Piercing".
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(kind_name(kind))
	if kind == Kind.RANGED or kind == Kind.MELEE:
		parts.append("%d hand%s" % [hands, "" if hands == 1 else "s"])
	if is_ranged():
		parts.append(range_text())
	if adds_armour():
		parts.append("Armour %+d" % armour)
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
	for key: String in ["name", "category"]:
		if not data.has(key):
			errors.append("%s: item '%s' has no \"%s\"." % [source, p_id, key])
			return null
	weapon.name = String(data["name"])
	var kind_text: String = String(data["category"])
	if not KINDS.has(kind_text):
		errors.append("%s: item '%s' has category \"%s\"; it must be one of %s." % [source, p_id, kind_text, ", ".join(KINDS.keys())])
		return null
	weapon.kind = KINDS[kind_text]
	var handed: bool = weapon.kind == Kind.RANGED or weapon.kind == Kind.MELEE
	if handed:
		if not data.has("hands"):
			errors.append("%s: item '%s' has no \"hands\"." % [source, p_id])
			return null
		weapon.hands = int(data["hands"])
		if weapon.hands != 1 and weapon.hands != 2:
			errors.append("%s: weapon '%s' takes %d hands; it must be 1 or 2." % [source, p_id, weapon.hands])
			return null
	else:
		if data.has("hands"):
			errors.append("%s: %s '%s' has \"hands\"; grenades take none, and the keywords of other items say what they take (HELD)." % [source, kind_text, p_id])
			return null
		weapon.hands = 0
	if weapon.adds_armour():
		# A shield may add none (the Heavy Ballistic Shield gives COVER instead; brief 013).
		var least: int = 0 if weapon.kind == Kind.SHIELD else 1
		if not data.has("armour") or not (data["armour"] is int or data["armour"] is float) or int(data["armour"]) < least:
			errors.append("%s: %s '%s' needs \"armour\", a whole number of at least %d." % [source, kind_text, p_id, least])
			return null
		weapon.armour = int(data["armour"])
	elif data.has("armour"):
		errors.append("%s: %s '%s' has \"armour\"; only armour and shields do." % [source, kind_text, p_id])
		return null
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
	var item_source: String = "%s: item '%s'" % [source, p_id]
	weapon.model_keywords = KeywordRegistry.standard().parse(
		data.get("model_keywords", []), Keyword.Holder.MODEL, -1, item_source, keyword_errors
	)
	if not keyword_errors.is_empty():
		errors.append_array(keyword_errors)
		return null
	var ability_errors: PackedStringArray = PackedStringArray()
	weapon.abilities = AbilityRegistry.standard().parse(data.get("abilities", []), item_source, ability_errors)
	if not ability_errors.is_empty():
		errors.append_array(ability_errors)
		return null
	weapon.not_implemented = NotImplemented.parse(data.get("not_implemented", []), item_source, errors)
	if weapon.not_implemented.size() == 1 and weapon.not_implemented[0].has(NotImplemented.ERROR):
		return null
	if weapon.kind == Kind.SHIELD and not weapon.has_keyword(SHIELD_KEYWORD):
		errors.append("%s: shield '%s' must have %s." % [source, p_id, KeywordRegistry.label_of(SHIELD_KEYWORD).to_upper()])
		return null
	var cost: Variant = data.get("cost", null)
	if cost != null and not ((cost is int or cost is float) and float(cost) >= 0.0):
		errors.append("%s: item '%s' has \"cost\" %s; it must be a number or null." % [source, p_id, str(cost)])
		return null
	weapon.cost = cost
	var rule_errors: PackedStringArray = PackedStringArray()
	var restrictions: Array[LoadoutRule] = LoadoutRule.parse_list(data.get("restrictions", []), null, "%s: item '%s'" % [source, p_id], rule_errors)
	if not rule_errors.is_empty():
		errors.append_array(rule_errors)
		return null
	weapon.restrictions = restrictions
	return weapon
