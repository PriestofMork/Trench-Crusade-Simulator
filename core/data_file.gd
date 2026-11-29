class_name DataFile
extends RefCounted
## Reading a JSON data file in core: one place for the read, the parse and
## the "not a JSON object" error, with the parser's line and message.


## The JSON object in `path`, or null with the reason in `errors`.
static func read_object(path: String, errors: PackedStringArray) -> Variant:
	if not FileAccess.file_exists(path):
		errors.append("%s: no such file." % path)
		return null
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s is not valid JSON (line %d: %s)." % [path, json.get_error_line(), json.get_error_message()])
		return null
	if not json.data is Dictionary:
		errors.append("%s is not a JSON object." % path)
		return null
	return json.data
