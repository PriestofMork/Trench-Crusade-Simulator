class_name EquipmentRule
extends RefCounted
## One of a unit's equipment rules (ruling 2 of brief 011): for the item
## categories it names, the unit may take only the listed items ("only"), or
## any item but the listed ones ("refused"). Categories no rule names are
## unrestricted; a unit without rules allows everything. Items it always comes
## with (pre-equipped) are not checked.
##
## Data: "equipment_rules": [{"categories": ["ranged", "grenade"], "only":
## ["pistol", "war_cross"]}], each rule with "only" or "refused", not both.

var categories: Array[Weapon.Kind] = []
var only: Array[StringName] = []
var refused: Array[StringName] = []


## From one rule's data, or null with the reason naming `source` added to
## `errors`. Every item named must be in `catalog`.
static func parse(data: Variant, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> EquipmentRule:
	if not data is Dictionary:
		errors.append("%s: an equipment rule must be an object." % source)
		return null
	var rule: EquipmentRule = EquipmentRule.new()
	var raw_categories: Variant = data.get("categories", [])
	if not raw_categories is Array or (raw_categories as Array).is_empty():
		errors.append("%s: an equipment rule needs \"categories\", a list such as [\"ranged\", \"grenade\"]." % source)
		return null
	for name: Variant in raw_categories:
		if not Weapon.KINDS.has(String(name)):
			errors.append("%s: equipment rule names an unknown category \"%s\"." % [source, name])
			return null
		rule.categories.append(Weapon.KINDS[String(name)])
	if data.has("only") == data.has("refused"):
		errors.append("%s: an equipment rule needs \"only\" or \"refused\" (one of them)." % source)
		return null
	var list: Variant = data.get("only", data.get("refused"))
	if not list is Array:
		errors.append("%s: the items of an equipment rule must be a list of item ids." % source)
		return null
	var ids: Array[StringName] = []
	for id: Variant in list:
		var item_id: StringName = StringName(String(id))
		if not catalog.has(item_id):
			errors.append("%s: equipment rule names an unknown item '%s'." % [source, item_id])
			return null
		ids.append(item_id)
	if data.has("only"):
		rule.only = ids
	else:
		rule.refused = ids
	return rule


func covers(item: Weapon) -> bool:
	return categories.has(item.kind)


## Why a unit called `unit_name` with this rule may not take `item`, or "".
func error(item: Weapon, catalog: ItemCatalog, unit_name: String) -> String:
	if not covers(item):
		return ""
	if not only.is_empty() and not only.has(item.id):
		return "%s may take %s only from: %s; not %s." % [unit_name, _categories_text(), _names(only, catalog), item.name]
	if refused.has(item.id):
		return "%s may not take %s." % [unit_name, item.name]
	return ""


## "Ranged weapons and grenades only: Pistol, War Cross".
func text(catalog: ItemCatalog) -> String:
	if not only.is_empty():
		return "%s only: %s" % [_categories_text().capitalize(), _names(only, catalog)]
	return "%s not: %s" % [_categories_text().capitalize(), _names(refused, catalog)]


func _categories_text() -> String:
	var names: PackedStringArray = PackedStringArray()
	for kind: Weapon.Kind in categories:
		names.append({
			Weapon.Kind.RANGED: "ranged weapons", Weapon.Kind.MELEE: "melee weapons", Weapon.Kind.GRENADE: "grenades",
			Weapon.Kind.ARMOUR: "armour", Weapon.Kind.SHIELD: "shields", Weapon.Kind.EQUIPMENT: "equipment",
		}[kind])
	return " and ".join(names)


static func _names(ids: Array[StringName], catalog: ItemCatalog) -> String:
	var names: PackedStringArray = PackedStringArray()
	for id: StringName in ids:
		var item: Weapon = catalog.get_item(id)
		names.append(item.name if item != null else String(id))
	return ", ".join(names)
