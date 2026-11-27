class_name TagRegistry
extends RefCounted
## Every tag the game knows (brief 013b, ruling 4): the property tags below,
## every keyword (KeywordRegistry) and every ability (AbilityRegistry). A
## tag's name is looked up here; an unknown name is refused. Keywords and
## abilities are found by their label or id ("ARMOUR PIERCING",
## "armour_piercing"; "Bull's Eye", "bulls_eye"), in any case.
##
## A new faction or rank is a line in FACTIONS or RANKS.

## Faction tags of units (stored and shown; they matter where an item
## restriction or an ability names them).
const FACTIONS: Array[String] = ["NEW ANTIOCH", "PILGRIM", "TEST LEAGUE"]
const RANKS: Array[String] = ["ELITE", "TROOPER"]

static var _standard: TagRegistry = null

## What a name is, by key(): a PropertyTag, a Keyword or an Ability.
var _by_key: Dictionary[String, RefCounted] = {}
var _properties: Dictionary[StringName, PropertyTag] = {}


static func standard() -> TagRegistry:
	if _standard == null:
		_standard = TagRegistry.new()
		_standard._build()
	return _standard


## How names are compared: upper case, apostrophes dropped, anything but
## letters and digits a single space ("Bull's Eye" -> "BULLS EYE",
## "1-handed" -> "1 HANDED", "ignore_long_range" -> "IGNORE LONG RANGE").
static func key(name: String) -> String:
	var out: String = ""
	for c: String in name.to_upper().replace("'", "").replace("’", ""):
		var letter: bool = (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")
		out += c if letter else " "
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges()


func _build() -> void:
	for property: PropertyTag in [
		PropertyTag.new(&"melee", "MELEE", PropertyTag.Group.TYPE, "A melee weapon."),
		PropertyTag.new(&"ranged", "RANGED", PropertyTag.Group.TYPE,
			"A ranged weapon with this range in inches (a GRENADE has one too).", PropertyTag.Value.NUMBER),
		PropertyTag.new(&"shield", "SHIELD", PropertyTag.Group.TYPE, "A shield (it must be HELD)."),
		PropertyTag.new(&"armour", "ARMOUR", PropertyTag.Group.TYPE,
			"Adds this to its model's Armour. Without SHIELD: armour, and a model wears one.", PropertyTag.Value.NUMBER),
		PropertyTag.new(&"equipment", "EQUIPMENT", PropertyTag.Group.TYPE, "Equipment: no weapon, no armour."),
		PropertyTag.new(&"one_handed", "1-HANDED", PropertyTag.Group.HANDS, "Takes one hand of its kind."),
		PropertyTag.new(&"two_handed", "2-HANDED", PropertyTag.Group.HANDS, "Takes two hands of its kind."),
		PropertyTag.new(&"shoot_actions", "SHOOT ACTIONS", PropertyTag.Group.NUMBER,
			"This many separate Shoot actions with this weapon per activation.", PropertyTag.Value.WHOLE),
		PropertyTag.new(&"uses_per_game", "USES PER GAME", PropertyTag.Group.NUMBER,
			"Can be used this many times per game (not enforced yet: brief 014).", PropertyTag.Value.WHOLE),
	]:
		_add_property(property)
	for faction: String in FACTIONS:
		_add_property(PropertyTag.new(StringName(key(faction).to_lower().replace(" ", "_")), faction, PropertyTag.Group.FACTION, "Faction."))
	for rank: String in RANKS:
		_add_property(PropertyTag.new(StringName(rank.to_lower()), rank, PropertyTag.Group.RANK, "Rank."))
	for keyword: Keyword in KeywordRegistry.standard().all():
		_add_name(key(keyword.label), keyword)
		_add_name(key(String(keyword.id)), keyword)
	var abilities: AbilityRegistry = AbilityRegistry.standard()
	for id: StringName in abilities.ids():
		var ability: Ability = abilities.get_ability(id)
		_add_name(key(ability.label), ability)
		_add_name(key(String(id)), ability)


func _add_property(property: PropertyTag) -> void:
	_properties[property.id] = property
	_add_name(key(property.label), property)


func _add_name(name: String, what: RefCounted) -> void:
	if _by_key.has(name) and _by_key[name] != what:
		push_error("TagRegistry: the name '%s' is taken twice." % name)
		return
	_by_key[name] = what


## What `tag` names: a PropertyTag, a Keyword, an Ability, or null.
func lookup(tag_key: String) -> RefCounted:
	return _by_key.get(tag_key)


func property(id: StringName) -> PropertyTag:
	return _properties.get(id)


## The keyword id a name in brackets means ("GAS" -> &"gas"), or &"".
func keyword_id(name_key: String) -> StringName:
	var found: RefCounted = lookup(name_key)
	return (found as Keyword).id if found is Keyword else &""


## The value of property tag `tag` (null for NONE), or null with the reason
## added to `errors` (a refusal is told apart by `errors` growing).
static func property_value(property_tag: PropertyTag, tag: DataTag, source: String, errors: PackedStringArray) -> Variant:
	match property_tag.value_kind:
		PropertyTag.Value.NONE:
			if tag.form != DataTag.Form.PLAIN:
				errors.append("%s: tag '%s' takes no value; write %s." % [source, tag.text, property_tag.label])
			return null
		PropertyTag.Value.WHOLE:
			var whole: Variant = tag.whole_number() if tag.form == DataTag.Form.VALUED else null
			if whole == null or int(whole) < 1:
				errors.append("%s: tag '%s' needs a whole number of at least 1: %s(X)." % [source, tag.text, property_tag.label])
				return null
			return int(whole)
		PropertyTag.Value.NUMBER:
			if tag.form != DataTag.Form.VALUED or not tag.value is float or float(tag.value) < 0.0:
				errors.append("%s: tag '%s' needs a number: %s(X)." % [source, tag.text, property_tag.label])
				return null
			return float(tag.value)
	return null
