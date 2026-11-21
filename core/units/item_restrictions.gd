class_name ItemRestrictions
extends RefCounted
## Who may carry an item (ruling 2 of brief 011; Reinforced Armour: ELITE
## only). Data: "restrictions": {"only_keywords": ["ELITE"]}: only a unit with
## at least one of these keywords (faction, rank or model keyword, as
## Unit.tags() gives them) may take it. Empty: anyone.

## Upper case, spaces between words ("ELITE", "NEW ANTIOCH").
var only_keywords: PackedStringArray = PackedStringArray()


## "elite", "New_Antioch" → "ELITE", "NEW ANTIOCH".
static func normalised(tag: String) -> String:
	return tag.strip_edges().replace("_", " ").to_upper()


## From data (an object, possibly empty), or null with the reason naming
## `source` added to `errors`.
static func parse(data: Variant, source: String, errors: PackedStringArray) -> ItemRestrictions:
	var result: ItemRestrictions = ItemRestrictions.new()
	if data == null:
		return result
	if not data is Dictionary:
		errors.append("%s: \"restrictions\" must be an object." % source)
		return null
	for key: Variant in data:
		if String(key) != "only_keywords":
			errors.append("%s: unknown restriction \"%s\" (only \"only_keywords\" is known)." % [source, key])
			return null
	var only: Variant = data.get("only_keywords", [])
	if not only is Array:
		errors.append("%s: \"only_keywords\" must be a list of keywords." % source)
		return null
	for tag: Variant in only:
		if not (tag is String or tag is StringName) or String(tag).strip_edges() == "":
			errors.append("%s: \"only_keywords\" has %s; it must be keyword names." % [source, str(tag)])
			return null
		result.only_keywords.append(normalised(String(tag)))
	return result


func is_empty() -> bool:
	return only_keywords.is_empty()


## Why a unit with keywords `tags` (normalised) may not take `item_name`, or "".
func error(tags: PackedStringArray, item_name: String, unit_name: String) -> String:
	if only_keywords.is_empty():
		return ""
	for tag: String in only_keywords:
		if tags.has(tag):
			return ""
	return "%s is %s only; %s is not." % [item_name, " or ".join(only_keywords), unit_name]


## "ELITE only", or "".
func text() -> String:
	return "" if only_keywords.is_empty() else "%s only" % " or ".join(only_keywords)
