class_name RefusedItemsRule
extends LoadoutRule
## "category X, but not these items".

var categories: Array[Weapon.Kind] = []
var items: Array[StringName] = []


func read(data: Dictionary, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	categories = LoadoutRule.read_categories(data, source, errors)
	var ids: Variant = LoadoutRule.read_items(data, "items", catalog, source, errors)
	if categories.is_empty() or ids == null:
		return false
	items = ids
	return true


func item_error(context: Context, item: Weapon) -> String:
	if item.in_categories(categories) and items.has(item.id):
		return "%s may not take %s." % [context.unit.name, item.name]
	return ""


func text(catalog: ItemCatalog) -> String:
	return "%s not: %s" % [LoadoutRule.category_text(categories).capitalize(), LoadoutRule.item_names(items, catalog)]
