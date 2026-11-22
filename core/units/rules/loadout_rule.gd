class_name LoadoutRule
extends RefCounted
## One equipment rule, as data (brief 013: a small, data-driven rule list on a
## unit, usable on items too). Each kind is a subclass in core/units/rules/
## listed in KINDS and made by _make(); adding a kind is a new file plus a line in each.
##
## On a unit ("equipment_rules"), a rule is asked about each item the model
## takes (not its fixed kit). On an item ("restrictions", in the item file or
## in a faction's armoury), it is asked about that item. Data:
##   {"rule": "no_category", "categories": ["armour"]}
##   {"rule": "only_items", "categories": ["ranged", "grenade"], "items": ["pistol"]}
##   {"rule": "refused_items", "categories": ["melee"], "items": ["great_hammer"]}
##   {"rule": "max_cost", "ducats": 10}
##   {"rule": "model_keyword", "keywords": ["ELITE"], "units": ["mechanized_heavy_infantry"]}
##   {"rule": "needs_item", "items": ["machine_armour"]}
##   {"rule": "needs_item_keyword", "keyword": "bayonet_lug"}
##   {"rule": "warband_limit", "count": 3}
## The brief 011 shapes still read: a unit rule without "rule" is only_items
## ("only") or refused_items ("refused"); item restrictions as an object
## {"only_keywords": [...]} become model_keyword.


## What a rule looks at: the unit, everything the model carries, the items,
## and what an item costs (for the faction the warband is of, else the item's
## own cost; null when not known).
class Context:
	extends RefCounted
	var unit: Unit
	var carried: Array[Weapon] = []
	var catalog: ItemCatalog
	var costs: Dictionary = {}

	func _init(p_unit: Unit, p_carried: Array[Weapon], p_catalog: ItemCatalog, p_costs: Dictionary = {}) -> void:
		unit = p_unit
		carried = p_carried
		catalog = p_catalog
		costs = p_costs

	func cost_of(item: Weapon) -> Variant:
		return costs.get(item.id, item.cost)


## The kinds there are, by name (a new kind: a file and a line here).
const KINDS: PackedStringArray = [
	"no_category", "only_items", "refused_items", "max_cost", "model_keyword", "needs_item", "needs_item_keyword",
	"warband_limit",
]


static func _make(kind: String) -> LoadoutRule:
	match kind:
		"no_category":
			return NoCategoryRule.new()
		"only_items":
			return OnlyItemsRule.new()
		"refused_items":
			return RefusedItemsRule.new()
		"max_cost":
			return MaxCostRule.new()
		"model_keyword":
			return ModelKeywordRule.new()
		"needs_item":
			return NeedsItemRule.new()
		"needs_item_keyword":
			return NeedsItemKeywordRule.new()
		"warband_limit":
			return WarbandLimitRule.new()
	return null


## Why the model may not take `item` by this rule, or "".
func item_error(_context: Context, _item: Weapon) -> String:
	return ""


## The most of the item a warband may take (warband_limit), or 0 for any.
func warband_limit() -> int:
	return 0


## The rule in a few words for the panel ("ELITE only").
func text(_catalog: ItemCatalog) -> String:
	return ""


## Reads the kind's own fields; false with the reason added to `errors`.
func read(_data: Dictionary, _catalog: ItemCatalog, _source: String, _errors: PackedStringArray) -> bool:
	return true


## A list of rules from data (a list, or a brief 011 restrictions object);
## null with the reasons in `errors`. `catalog` checks item names (null: not checked).
static func parse_list(data: Variant, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> Array[LoadoutRule]:
	var result: Array[LoadoutRule] = []
	if data == null:
		return result
	if data is Dictionary:
		data = _from_restrictions(data, source, errors)
		if data == null:
			return [] as Array[LoadoutRule]
	if not data is Array:
		errors.append("%s: rules must be a list." % source)
		return [] as Array[LoadoutRule]
	for raw: Variant in data:
		var rule: LoadoutRule = parse(raw, catalog, source, errors)
		if rule == null:
			return [] as Array[LoadoutRule]
		result.append(rule)
	return result


## One rule, or null with the reason in `errors`.
static func parse(data: Variant, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> LoadoutRule:
	if not data is Dictionary:
		errors.append("%s: an equipment rule must be an object." % source)
		return null
	var kind: String = String(data.get("rule", ""))
	if kind == "":
		# The brief 011 shape: categories with "only" or "refused".
		if data.has("only") == data.has("refused"):
			errors.append("%s: an equipment rule needs \"only\" or \"refused\" (one of them), or a \"rule\"." % source)
			return null
		kind = "only_items" if data.has("only") else "refused_items"
		data = data.duplicate()
		data["items"] = data.get("only", data.get("refused"))
	var rule: LoadoutRule = _make(kind)
	if rule == null:
		errors.append("%s: unknown equipment rule \"%s\" (known: %s)." % [source, kind, ", ".join(KINDS)])
		return null
	return rule if rule.read(data, catalog, source, errors) else null


static func _from_restrictions(data: Dictionary, source: String, errors: PackedStringArray) -> Variant:
	var result: Array = []
	for key: Variant in data:
		match String(key):
			"only_keywords":
				result.append({"rule": "model_keyword", "keywords": data[key]})
			_:
				errors.append("%s: unknown restriction \"%s\" (write a list of rules)." % [source, key])
				return null
	return result


## Why `item` may not be taken under `rules`, or "".
static func first_error(rules: Array[LoadoutRule], context: Context, item: Weapon) -> String:
	for rule: LoadoutRule in rules:
		var error: String = rule.item_error(context, item)
		if error != "":
			return error
	return ""


## The texts of `rules`, joined ("ELITE only, needs Machine Armour").
static func texts(rules: Array[LoadoutRule], catalog: ItemCatalog) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for rule: LoadoutRule in rules:
		var text: String = rule.text(catalog)
		if text != "":
			parts.append(text)
	return ", ".join(parts)


## Upper case, spaces between words ("elite", "New_Antioch" -> "ELITE", "NEW ANTIOCH").
static func normalised(tag: String) -> String:
	return tag.strip_edges().replace("_", " ").to_upper()


# --- Helpers for the kinds ----------------------------------------------------


static func read_categories(data: Dictionary, source: String, errors: PackedStringArray) -> Array[Weapon.Kind]:
	var result: Array[Weapon.Kind] = []
	var raw: Variant = data.get("categories", [])
	if not raw is Array or (raw as Array).is_empty():
		errors.append("%s: an equipment rule needs \"categories\", a list such as [\"ranged\", \"grenade\"]." % source)
		return result
	for name: Variant in raw:
		if not Weapon.KINDS.has(String(name)):
			errors.append("%s: equipment rule names an unknown category \"%s\"." % [source, name])
			return [] as Array[Weapon.Kind]
		result.append(Weapon.KINDS[String(name)])
	return result


static func read_items(data: Dictionary, key: String, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> Variant:
	var raw: Variant = data.get(key, [])
	if not raw is Array:
		errors.append("%s: \"%s\" must be a list of item ids." % [source, key])
		return null
	var ids: Array[StringName] = []
	for id: Variant in raw:
		var item_id: StringName = StringName(String(id))
		if catalog != null and not catalog.has(item_id):
			errors.append("%s: equipment rule names an unknown item '%s'." % [source, item_id])
			return null
		ids.append(item_id)
	return ids


static func category_text(categories: Array[Weapon.Kind]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for kind: Weapon.Kind in categories:
		names.append({
			Weapon.Kind.RANGED: "ranged weapons", Weapon.Kind.MELEE: "melee weapons", Weapon.Kind.GRENADE: "grenades",
			Weapon.Kind.ARMOUR: "armour", Weapon.Kind.SHIELD: "shields", Weapon.Kind.EQUIPMENT: "equipment",
		}[kind])
	return " and ".join(names)


static func item_names(ids: Array[StringName], catalog: ItemCatalog) -> String:
	var names: PackedStringArray = PackedStringArray()
	for id: StringName in ids:
		var item: Weapon = catalog.get_item(id) if catalog != null else null
		names.append(item.name if item != null else String(id).replace("_", " ").capitalize())
	return ", ".join(names)
