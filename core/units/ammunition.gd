class_name Ammunition
extends RefCounted
## Brief 024, Incendiary Ammunition (docs/rules/heretic-legion.md, Items): an
## item with AMMUNITION(X) is assigned in the warband builder to one weapon
## its model carries that has none of the keywords its AMMUNITION NOT(Y)
## names (the data's check). That weapon gains keywords X. The assignment is
## stored per model ("ammunition": {ammunition item id: weapon item id}) and
## carried by PlaceModelCommand; the model then carries the loaded weapon, a
## catalog item made on demand ("<weapon>@<ammunition>": loaded_id()), so
## every rule sees the added keywords like any other.

const SEPARATOR: String = "@"
const ADDS: StringName = &"ammunition"
const REFUSES: StringName = &"ammunition_not"

## Loaded weapons already made, by id.
static var _loaded: Dictionary[StringName, Weapon] = {}


## Whether `item` is ammunition (AMMUNITION(X)).
static func is_ammunition(item: Weapon) -> bool:
	return item != null and item.has_keyword(ADDS)


## The keywords `ammunition` adds to its weapon.
static func added(ammunition: Weapon) -> Array[StringName]:
	return _names(ammunition, ADDS)


## The keywords a weapon must not have to take `ammunition`.
static func refused(ammunition: Weapon) -> Array[StringName]:
	return _names(ammunition, REFUSES)


static func _names(item: Weapon, id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for entry: KeywordEntry in item.keywords:
		if entry.id() == id:
			for name: Variant in entry.value:
				result.append(StringName(String(name)))
	return result


## Why `ammunition` may not go on `weapon`, or "".
static func weapon_error(ammunition: Weapon, weapon: Weapon) -> String:
	if weapon == null or weapon.is_equipment():
		return "%s goes on a weapon." % ammunition.name
	for id: StringName in refused(ammunition) + added(ammunition):
		if weapon.has_keyword(id):
			return "%s cannot go on the %s (it has %s)." % [ammunition.name, weapon.name, KeywordRegistry.label_of(id).to_upper()]
	return ""


## The id of `weapon_id` loaded with `ammunition_id`.
static func loaded_id(weapon_id: StringName, ammunition_id: StringName) -> StringName:
	return StringName("%s%s%s" % [weapon_id, SEPARATOR, ammunition_id])


## The loaded weapon `id` names ("<weapon>@<ammunition>"), made from
## `catalog`'s items, or null if it names none.
static func loaded(catalog: ItemCatalog, id: StringName) -> Weapon:
	if _loaded.has(id):
		return _loaded[id]
	var parts: PackedStringArray = String(id).split(SEPARATOR)
	if parts.size() != 2:
		return null
	var weapon: Weapon = catalog.get_item(StringName(parts[0]))
	var ammunition: Weapon = catalog.get_item(StringName(parts[1]))
	if weapon == null or not is_ammunition(ammunition):
		return null
	var extra: Array[KeywordEntry] = []
	for keyword_id: StringName in added(ammunition):
		var keyword: Keyword = KeywordRegistry.standard().get_keyword(keyword_id)
		if keyword != null and not weapon.has_keyword(keyword_id):
			extra.append(KeywordEntry.new(keyword, null))
	var result: Weapon = weapon.loaded_copy(id, "%s (%s)" % [weapon.name, ammunition.name], extra)
	_loaded[id] = result
	return result


## Why the assignments `ammunition` (ammunition id -> weapon id) do not fit
## the items `carried` (every item of the model, by id), or "": each
## ammunition carried is assigned once, to a weapon it carries that may take it.
static func assignment_error(ammunition: Dictionary, carried: Array[StringName], catalog: ItemCatalog) -> String:
	for id: StringName in carried:
		var item: Weapon = catalog.get_item(id)
		if is_ammunition(item) and not ammunition.has(id):
			return "%s: choose the weapon it goes on." % item.name
	for key: Variant in ammunition:
		var ammo: Weapon = catalog.get_item(StringName(String(key)))
		if not is_ammunition(ammo) or not carried.has(StringName(String(key))):
			return "It carries no ammunition '%s'." % key
		var weapon_id: StringName = StringName(String(ammunition[key]))
		if not carried.has(weapon_id):
			return "%s: the model carries no '%s'." % [ammo.name, weapon_id]
		var error: String = weapon_error(ammo, catalog.get_item(weapon_id))
		if error != "":
			return error
	return ""


## The weapons of `carried` that `ammunition` may go on, by id.
static func allowed_weapons(ammunition: Weapon, carried: Array[StringName], catalog: ItemCatalog) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in carried:
		if not result.has(id) and weapon_error(ammunition, catalog.get_item(id)) == "":
			result.append(id)
	return result
