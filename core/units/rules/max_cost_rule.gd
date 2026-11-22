class_name MaxCostRule
extends LoadoutRule
## "no item costing more than N ducats". An item whose cost is not known
## passes.

var ducats: float = 0.0


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	if not (data.get("ducats") is int or data.get("ducats") is float):
		errors.append("%s: a max_cost rule needs \"ducats\", a number." % source)
		return false
	ducats = float(data["ducats"])
	return true


func item_error(context: Context, item: Weapon) -> String:
	var cost: Variant = context.cost_of(item)
	if (cost is int or cost is float) and float(cost) > ducats:
		return "%s may not take items costing more than %d ducats (%s costs %d)." % [context.unit.name, int(ducats), item.name, int(cost)]
	return ""


func text(_catalog: ItemCatalog) -> String:
	return "Items up to %d ducats" % int(ducats)
