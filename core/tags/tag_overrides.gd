class_name TagOverrides
extends RefCounted
## House rules and fixes on top of the item and unit files (brief 013b,
## ruling 6): per item or unit id, tags to remove and tags to add. The
## catalogs apply them to a file's tags right after reading it, before the
## tags are checked. Read from data/overrides.json (public, invented test
## data) and data/private/overrides.json (gitignored), both optional; the
## importer never writes them.
##
##   {"items": {"shovel": {"remove": ["EQUIPMENT"], "add": ["MELEE", "2-HANDED"]}},
##    "units": {"yeoman": {"add": ["TOUGH"]}}}
##
## "remove" takes tags off by name ("AUTOMATIC" removes AUTOMATIC(2); with a
## value, only that value). "add" appends a tag, or replaces the one of the
## same name ("ARMOUR(2)" replaces ARMOUR(1)). Removing comes first.

const FILE: String = "res://data/overrides.json"
const PRIVATE_FILE: String = "res://data/private/overrides.json"
const ITEMS: String = "items"
const UNITS: String = "units"

static var _standard: TagOverrides = null

## ITEMS or UNITS -> id -> list of {"remove": [...], "add": [...]} (one per file).
var _entries: Dictionary = {ITEMS: {}, UNITS: {}}
## Why an overrides file was refused (empty if all were fine).
var errors: PackedStringArray = PackedStringArray()


## The overrides of the two files (read once).
static func standard() -> TagOverrides:
	if _standard == null:
		_standard = TagOverrides.new()
		for path: String in [FILE, PRIVATE_FILE]:
			if FileAccess.file_exists(path):
				_standard.read(JSON.parse_string(FileAccess.get_file_as_string(path)), path)
		for error: String in _standard.errors:
			push_error("TagOverrides: %s" % error)
	return _standard


## Adds the overrides of `data` (one file's contents; `source` names it).
func read(data: Variant, source: String) -> void:
	if not data is Dictionary:
		errors.append("%s is not a JSON object." % source)
		return
	for section: Variant in data:
		if section != ITEMS and section != UNITS:
			errors.append("%s: \"%s\" is neither \"items\" nor \"units\"." % [source, section])
			continue
		if not data[section] is Dictionary:
			errors.append("%s: \"%s\" must be an object of ids." % [source, section])
			continue
		for id: Variant in data[section]:
			var entry: Variant = data[section][id]
			if not entry is Dictionary:
				errors.append("%s: %s '%s' must be {\"add\": [...], \"remove\": [...]}." % [source, section, id])
				continue
			var ok: bool = true
			for key: Variant in entry:
				if (key != "add" and key != "remove") or not entry[key] is Array:
					errors.append("%s: %s '%s' has \"%s\"; only \"add\" and \"remove\", each a list of tags." % [source, section, id, key])
					ok = false
			if not ok:
				continue
			var lists: Dictionary = _entries[section]
			if not lists.has(String(id)):
				lists[String(id)] = []
			(lists[String(id)] as Array).append({"add": entry.get("add", []), "remove": entry.get("remove", []), "source": source})


## The ids of `section` (ITEMS or UNITS) that have overrides.
func ids(section: String) -> PackedStringArray:
	return PackedStringArray((_entries[section] as Dictionary).keys())


## `tags` (a file's tag list) with the overrides for `id` in `section`
## applied; refused tags in the overrides add their reasons to `errors_out`.
func apply(section: String, id: StringName, tags: Variant, errors_out: PackedStringArray) -> Variant:
	var lists: Array = (_entries[section] as Dictionary).get(String(id), [])
	if lists.is_empty() or not tags is Array:
		return tags
	var result: Array = (tags as Array).duplicate()
	for entry: Dictionary in lists:
		var where: String = "%s: %s '%s'" % [entry["source"], section, id]
		for text: Variant in entry["remove"]:
			var gone: DataTag = DataTag.parse(String(text), where, errors_out)
			if gone == null:
				continue
			result = result.filter(func(existing: Variant) -> bool: return not _matches(existing, gone))
		for text: Variant in entry["add"]:
			var added: DataTag = DataTag.parse(String(text), where, errors_out)
			if added == null:
				continue
			var replaced: bool = false
			for i: int in result.size():
				var existing: DataTag = _quiet_parse(result[i])
				if existing != null and existing.key == added.key:
					result[i] = added.text
					replaced = true
					break
			if not replaced:
				result.append(added.text)
	return result


## Whether tag text `existing` is what `gone` removes: the same name, and
## the same value if `gone` has one.
static func _matches(existing: Variant, gone: DataTag) -> bool:
	var tag: DataTag = _quiet_parse(existing)
	if tag == null or tag.key != gone.key:
		return false
	return gone.form == DataTag.Form.PLAIN or (tag.form == gone.form and str(tag.value) == str(gone.value))


static func _quiet_parse(text: Variant) -> DataTag:
	if not (text is String or text is StringName):
		return null
	return DataTag.parse(String(text), "", PackedStringArray())
