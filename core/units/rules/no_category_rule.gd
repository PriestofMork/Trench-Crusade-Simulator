class_name NoCategoryRule
extends LoadoutRule
## "no items of category X" (no armour, no ranged weapons).

var categories: Array[Weapon.Kind] = []


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	categories = LoadoutRule.read_categories(data, source, errors)
	return not categories.is_empty()


func item_error(context: Context, item: Weapon) -> String:
	if item.in_categories(categories):
		return "%s may not take %s (%s)." % [context.unit.name, LoadoutRule.category_text(categories), item.name]
	return ""


func text(_catalog: ItemCatalog) -> String:
	return "No %s" % LoadoutRule.category_text(categories)
