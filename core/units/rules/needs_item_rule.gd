class_name NeedsItemRule
extends LoadoutRule
## The model must also carry one of these items (the Heavy Ballistic Shield:
## Machine Armour).

var items: Array[StringName] = []


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	var ids: Variant = LoadoutRule.read_items(data, "items", null, source, errors)
	if ids == null or (ids as Array).is_empty():
		errors.append("%s: a needs_item rule needs \"items\"." % source)
		return false
	items = ids
	return true


func item_error(context: Context, item: Weapon) -> String:
	for other: Weapon in context.carried:
		if items.has(other.id):
			return ""
	return "%s needs %s." % [item.name, LoadoutRule.item_names(items, context.catalog).replace(", ", " or ")]


func text(catalog: ItemCatalog) -> String:
	return "needs %s" % LoadoutRule.item_names(items, catalog).replace(", ", " or ")
