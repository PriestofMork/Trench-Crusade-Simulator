class_name NeedsItemKeywordRule
extends LoadoutRule
## The model must also carry an item with this keyword (the Bayonet: a BAYONET
## LUG weapon).

var keyword: StringName = &""


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	keyword = StringName(String(data.get("keyword", "")))
	if not KeywordRegistry.standard().has(keyword):
		errors.append("%s: a needs_item_keyword rule names an unknown keyword '%s'." % [source, keyword])
		return false
	return true


func item_error(context: Context, item: Weapon) -> String:
	for other: Weapon in context.carried:
		if other != item and other.has_keyword(keyword):
			return ""
	return "%s needs a %s weapon." % [item.name, KeywordRegistry.label_of(keyword).to_upper()]


func text(_catalog: ItemCatalog) -> String:
	return "needs a %s weapon" % KeywordRegistry.label_of(keyword).to_upper()
