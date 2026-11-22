class_name WarbandLimitRule
extends LoadoutRule
## At most this many of the item in one warband (checked when a warband
## loads: Faction; a single model is not limited by it).

var count: int = 0


func read(data: Dictionary, _catalog: ItemCatalog, source: String, errors: PackedStringArray) -> bool:
	count = int(data.get("count", 0))
	if count < 1:
		errors.append("%s: a warband_limit rule needs \"count\", at least 1." % source)
		return false
	return true


func warband_limit() -> int:
	return count


func text(_catalog: ItemCatalog) -> String:
	return "at most %d per warband" % count
