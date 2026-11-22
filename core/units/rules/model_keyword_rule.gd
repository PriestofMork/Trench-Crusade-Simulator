class_name ModelKeywordRule
extends LoadoutRule
## "the item requires a keyword on the model" (ELITE only), or one of the
## named units: either matching is enough. Keywords are the unit's faction,
## rank and model keywords (Unit.tags()).

var keywords: PackedStringArray = PackedStringArray()
var units: Array[StringName] = []


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	for tag: Variant in data.get("keywords", []):
		keywords.append(LoadoutRule.normalised(String(tag)))
	for id: Variant in data.get("units", []):
		units.append(StringName(String(id)))
	if keywords.is_empty() and units.is_empty():
		errors.append("%s: a model_keyword rule needs \"keywords\" or \"units\"." % source)
		return false
	return true


func item_error(context: Context, item: Weapon) -> String:
	var tags: PackedStringArray = context.unit.tags()
	for tag: String in keywords:
		if tags.has(tag):
			return ""
	if units.has(context.unit.id):
		return ""
	return "%s is %s only; %s is not." % [item.name, _who(), context.unit.name]


func _who() -> String:
	var names: PackedStringArray = keywords.duplicate()
	for id: StringName in units:
		names.append(String(id).replace("_", " ").capitalize())
	return " or ".join(names)


func text(_catalog: ItemCatalog) -> String:
	return "%s only" % _who()
