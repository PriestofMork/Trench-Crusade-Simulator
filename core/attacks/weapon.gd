class_name Weapon
extends RefCounted
## One item a model carries, as data (data/items/<id>.json, and
## data/private/items/ when present): a name, one list of tags (brief 013b),
## builder fields (cost, limit, restrictions: a LoadoutRule list), and
## "not_implemented" for what the game cannot do yet (imported, shown greyed).
##
##   {"name": "Rivet Gun", "tags": ["RANGED(18)", "2-HANDED", "AUTOMATIC(3)",
##    "ARMOUR PIERCING"], "cost": null}
##
## The tags (TagRegistry; unknown ones are refused) give its type (MELEE,
## RANGED(X), GRENADE with RANGED(X), SHIELD, ARMOUR(X), EQUIPMENT), its
## hands (1-HANDED, 2-HANDED; none: no hand), numbers (SHOOT ACTIONS(X),
## USES PER GAME(X); +1 DICE and the like are keywords), its keywords, the
## model keywords it gives its model (LEADER, NEGATE(GAS)) and the abilities
## it gives (Bull's Eye). The fields below are read from them.
##
## The class keeps its old name (Weapon): every item, armour included, is one.

enum Kind { RANGED, MELEE, GRENADE, EQUIPMENT, ARMOUR, SHIELD }

## The kinds by name, as loadout rules name them ("categories").
const KINDS: Dictionary[String, Kind] = {
	"ranged": Kind.RANGED, "melee": Kind.MELEE, "grenade": Kind.GRENADE, "equipment": Kind.EQUIPMENT,
	"armour": Kind.ARMOUR, "shield": Kind.SHIELD,
}
## A shield must have this keyword (ruling 4 of brief 011).
const SHIELD_KEYWORD: StringName = &"held"
## The keyword that makes an item a grenade (with RANGED(X)).
const GRENADE_KEYWORD: StringName = &"grenade"
## The fields an item file may have besides its tags.
const FIELDS: Array[String] = ["name", "tags", "cost", "limit", "restrictions", "not_implemented"]

var id: StringName
var name: String
var kind: Kind
## Every type it has: one, or several weapon types (MELEE and RANGED on one
## weapon; brief 013b ruling 2). `kind` is the first of them.
var kinds: Array[Kind] = []
## 1 or 2 for weapons; 0 for grenades (ruling 18 of brief 010) and for
## equipment, armour and shields, whose keywords say what they take (HELD).
var hands: int = 1
## What an armour item or shield adds to the model's Armour (ruling 4 of
## brief 011); 0 for everything else.
var armour: int = 0
## For the warband builder later: ducats, or null when not given.
var cost: Variant = null
## For the warband builder later; null when not given.
var limit: Variant = null
## Who may carry it (ELITE only), checked when a model is placed.
var restrictions: Array[LoadoutRule] = []
## Inches; 0 for melee weapons and equipment.
var range_inches: float = 0.0
## Shoot actions per activation with this weapon (ruling 22 of brief 010:
## 2 gives a second Shoot, with this weapon only).
var shoot_actions: int = 1
## USES PER GAME(X); 0: no limit. Each Shoot with it is a use (ModelState.item_uses; brief 014).
var uses_per_game: int = 0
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


## Whether it has type `p_kind` (among several, if it has several).
func has_kind(p_kind: Kind) -> bool:
	return kinds.has(p_kind) if not kinds.is_empty() else kind == p_kind


## Whether it is in one of `categories` (loadout rules).
func in_categories(categories: Array[Kind]) -> bool:
	for k: Kind in categories:
		if has_kind(k):
			return true
	return false


## Whether it is used with the Shoot action: a ranged weapon or a grenade.
func is_ranged() -> bool:
	return has_kind(Kind.RANGED) or has_kind(Kind.GRENADE)


func is_melee() -> bool:
	return has_kind(Kind.MELEE)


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
## keyword the game does not implement (imported, NotImplemented). It is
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


## A copy of this item as `p_id`, named `p_name`, with keywords `extra`
## added (brief 024: a weapon loaded with ammunition; Ammunition).
func loaded_copy(p_id: StringName, p_name: String, extra: Array[KeywordEntry]) -> Weapon:
	var copy: Weapon = Weapon.new()
	copy.id = p_id
	copy.name = p_name
	copy.kind = kind
	copy.kinds = kinds.duplicate()
	copy.hands = hands
	copy.armour = armour
	copy.cost = cost
	copy.limit = limit
	copy.restrictions = restrictions.duplicate()
	copy.range_inches = range_inches
	copy.shoot_actions = shoot_actions
	copy.uses_per_game = uses_per_game
	copy.keywords = keywords.duplicate()
	copy.keywords.append_array(extra)
	copy.abilities = abilities.duplicate()
	copy.model_keywords = model_keywords.duplicate()
	copy.not_implemented = not_implemented.duplicate()
	return copy


## "Bolt Carbine: RANGED(22), 2-HANDED, +1 DICE".
func describe() -> String:
	return "%s: %s" % [name, ", ".join(tag_texts())]


## Its property tags in the order shown and written (ruling 9 of brief
## 013b): type, hands, range and numbers. GRENADE and the signed keywords
## (+1 DICE) are keywords, placed here too.
func property_tag_texts() -> PackedStringArray:
	var tags: TagRegistry = TagRegistry.standard()
	var result: PackedStringArray = PackedStringArray()
	if kind == Kind.GRENADE:
		result.append(KeywordRegistry.label_of(GRENADE_KEYWORD).to_upper())
	if is_melee():
		result.append(tags.property(&"melee").text())
	if is_ranged():
		result.append(tags.property(&"ranged").text(range_inches))
	if kind == Kind.SHIELD:
		result.append(tags.property(&"shield").text())
	if kind == Kind.ARMOUR or (kind == Kind.SHIELD and armour > 0):
		result.append(tags.property(&"armour").text(armour))
	if kind == Kind.EQUIPMENT:
		result.append(tags.property(&"equipment").text())
	if has_kind(Kind.RANGED) or is_melee():
		result.append(tags.property(&"one_handed" if hands == 1 else &"two_handed").text())
	if shoot_actions > 1:
		result.append(tags.property(&"shoot_actions").text(shoot_actions))
	if uses_per_game > 0:
		result.append(tags.property(&"uses_per_game").text(uses_per_game))
	for entry: KeywordEntry in number_keywords():
		result.append(entry.tag_text())
	return result


## Its signed keywords (+1 DICE, -1 INJURY DICE, +1 INJURY MODIFIER), shown
## with the numbers.
func number_keywords() -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	for entry: KeywordEntry in keywords:
		if entry.keyword.value_kind == Keyword.Value.SIGNED:
			result.append(entry)
	return result


## Its keywords shown after the numbers: all but GRENADE and the signed ones.
func other_keywords() -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	for entry: KeywordEntry in keywords:
		if entry.keyword.value_kind != Keyword.Value.SIGNED and entry.id() != GRENADE_KEYWORD:
			result.append(entry)
	return result


## Every tag it has, in order: property_tag_texts(), its other keywords, the
## model keywords it gives, the abilities it gives. What the importer writes.
func tag_texts() -> PackedStringArray:
	var result: PackedStringArray = property_tag_texts()
	for entry: KeywordEntry in other_keywords() + model_keywords:
		result.append(entry.tag_text())
	for ability: Ability in abilities:
		result.append(ability.label)
	return result


## The range as shown: 10", 7.5".
func range_text() -> String:
	var rounded: float = snappedf(range_inches, 0.1)
	return ("%d\"" % int(rounded)) if is_equal_approx(rounded, roundf(rounded)) else ("%.1f\"" % rounded)


## An item from its data, or null with the reason the data is refused added
## to `errors`. `source` names the file for the message.
static func parse(p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray) -> Weapon:
	var weapon: Weapon = Weapon.new()
	weapon.id = p_id
	var where: String = "%s: item '%s'" % [source, p_id]
	for key: Variant in data:
		if not FIELDS.has(String(key)):
			errors.append("%s has \"%s\"; an item has only %s (type, hands, range and numbers are tags)." % [where, key, ", ".join(FIELDS)])
			return null
	if not data.has("name"):
		errors.append("%s has no \"name\"." % where)
		return null
	weapon.name = String(data["name"])
	if not data.get("tags") is Array:
		errors.append("%s needs \"tags\", a list of tags." % where)
		return null
	if not weapon._read_tags(data["tags"], where, errors):
		return null
	weapon.not_implemented = NotImplemented.parse(data.get("not_implemented", []), where, errors)
	if weapon.not_implemented.size() == 1 and weapon.not_implemented[0].has(NotImplemented.ERROR):
		return null
	var cost: Variant = data.get("cost", null)
	if cost != null and not ((cost is int or cost is float) and float(cost) >= 0.0):
		errors.append("%s has \"cost\" %s; it must be a number or null." % [where, str(cost)])
		return null
	weapon.cost = cost
	weapon.limit = data.get("limit", null)
	var rule_errors: PackedStringArray = PackedStringArray()
	var restrictions: Array[LoadoutRule] = LoadoutRule.parse_list(data.get("restrictions", []), null, where, rule_errors)
	if not rule_errors.is_empty():
		errors.append_array(rule_errors)
		return null
	weapon.restrictions = restrictions
	return weapon


## Reads `raw` (the tag texts) into the fields; false, with the reasons
## added to `errors`, if any is refused.
func _read_tags(raw: Array, where: String, errors: PackedStringArray) -> bool:
	var registry: TagRegistry = TagRegistry.standard()
	var seen: Array[String] = []
	var types: Dictionary[StringName, Variant] = {}
	var hand_counts: Array[int] = []
	var keyword_tags: Array = []
	for value: Variant in raw:
		if not (value is String or value is StringName):
			errors.append("%s: a tag must be text, got %s." % [where, str(value)])
			return false
		var tag: DataTag = DataTag.parse(String(value), where, errors)
		if tag == null:
			return false
		if seen.has(tag.key):
			errors.append("%s: tag '%s' is listed twice." % [where, tag.text])
			return false
		seen.append(tag.key)
		var found: RefCounted = registry.lookup(tag.key)
		if found == null:
			errors.append("%s: unknown tag '%s'." % [where, tag.text])
			return false
		if found is Ability:
			if tag.form != DataTag.Form.PLAIN:
				errors.append("%s: ability '%s' takes no value." % [where, tag.text])
				return false
			abilities.append(found as Ability)
		elif found is Keyword:
			if (found as Keyword).id == GRENADE_KEYWORD:
				types[GRENADE_KEYWORD] = null
			keyword_tags.append([found, tag])
		else:
			var property_tag: PropertyTag = found
			var count: int = errors.size()
			var property_value: Variant = TagRegistry.property_value(property_tag, tag, where, errors)
			if errors.size() > count:
				return false
			match property_tag.group:
				PropertyTag.Group.TYPE:
					types[property_tag.id] = property_value
				PropertyTag.Group.HANDS:
					hand_counts.append(1 if property_tag.id == &"one_handed" else 2)
				PropertyTag.Group.NUMBER:
					if property_tag.id == &"shoot_actions":
						shoot_actions = int(property_value)
					else:
						uses_per_game = int(property_value)
				_:
					errors.append("%s: '%s' is a unit's tag, not an item's." % [where, tag.text])
					return false
	if not _read_type(types, where, errors):
		return false
	var handed: bool = has_kind(Kind.RANGED) or is_melee()
	if hand_counts.size() > 1:
		errors.append("%s has both 1-HANDED and 2-HANDED." % where)
		return false
	if handed and hand_counts.is_empty():
		errors.append("%s is a weapon: it needs 1-HANDED or 2-HANDED." % where)
		return false
	if not handed and not hand_counts.is_empty():
		errors.append("%s: only MELEE and RANGED weapons take hands (a grenade takes none; HELD says what other items take)." % where)
		return false
	hands = hand_counts[0] if handed else 0
	if shoot_actions > 1 and not is_ranged():
		errors.append("%s: SHOOT ACTIONS(X) is for ranged weapons only." % where)
		return false
	for pair: Array in keyword_tags:
		var keyword: Keyword = pair[0]
		# On a weapon of several types, the keyword is checked against the type it is for.
		var for_kind: Kind = kind
		for k: Kind in kinds:
			if keyword.kinds.is_empty() or keyword.kinds.has(k):
				for_kind = k
				break
		var entry: KeywordEntry = KeywordRegistry.standard().entry_from_tag(keyword, pair[1], keyword.holder, for_kind, where, errors)
		if entry == null:
			return false
		if keyword.holder == Keyword.Holder.MODEL:
			model_keywords.append(entry)
		else:
			keywords.append(entry)
	KeywordRegistry.warn_yielding(model_keywords, where)
	if kind == Kind.SHIELD and not has_keyword(SHIELD_KEYWORD):
		errors.append("%s is a shield: it must be %s." % [where, KeywordRegistry.label_of(SHIELD_KEYWORD).to_upper()])
		return false
	return true


## The kinds, range and Armour from the type tags `types` (id -> value):
## one type, with RANGED(X) beside GRENADE and ARMOUR(X) beside SHIELD, or
## several weapon types (MELEE with RANGED(X) or GRENADE; brief 013b ruling
## 2). False, with the reason, if they do not make an item.
func _read_type(types: Dictionary[StringName, Variant], where: String, errors: PackedStringArray) -> bool:
	var found: Array[Kind] = []
	if types.has(GRENADE_KEYWORD):
		found.append(Kind.GRENADE)
	elif types.has(&"ranged"):
		found.append(Kind.RANGED)
	if types.has(&"melee"):
		found.append(Kind.MELEE)
	if types.has(&"shield"):
		found.append(Kind.SHIELD)
	elif types.has(&"armour"):
		found.append(Kind.ARMOUR)
	if types.has(&"equipment"):
		found.append(Kind.EQUIPMENT)
	var weapon_kinds: int = 0
	for k: Kind in found:
		if k == Kind.MELEE or k == Kind.RANGED or k == Kind.GRENADE:
			weapon_kinds += 1
	if found.is_empty() or (found.size() > 1 and weapon_kinds != found.size()):
		var names: PackedStringArray = PackedStringArray()
		for k: Kind in found:
			names.append(kind_name(k).to_upper())
		errors.append("%s needs one type: MELEE, RANGED(X), GRENADE with RANGED(X), SHIELD, ARMOUR(X) or EQUIPMENT, or several weapon types (it has %s)." % [
			where, "none" if names.is_empty() else ", ".join(names)
		])
		return false
	kinds = found
	kind = kinds[0]
	if is_ranged():
		if not types.has(&"ranged") or float(types[&"ranged"]) <= 0.0:
			errors.append("%s needs a range of more than 0: RANGED(X)." % where)
			return false
		range_inches = float(types[&"ranged"])
	if types.has(&"armour"):
		var value: float = float(types[&"armour"])
		armour = int(value)
		if value != float(armour) or (kind == Kind.ARMOUR and armour < 1):
			errors.append("%s: ARMOUR(X) needs a whole number%s." % [where, " of at least 1" if kind == Kind.ARMOUR else ""])
			return false
	return true
