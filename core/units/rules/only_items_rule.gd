class_name OnlyItemsRule
extends LoadoutRule
## "category X only from this list of items".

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
	if item.in_categories(categories) and not items.has(item.id):
		return "%s may take %s only from: %s; not %s." % [
			context.unit.name, LoadoutRule.category_text(categories), LoadoutRule.item_names(items, context.catalog), item.name
		]
	return ""


func text(catalog: ItemCatalog) -> String:
	return "%s only: %s" % [LoadoutRule.category_text(categories).capitalize(), LoadoutRule.item_names(items, catalog)]
