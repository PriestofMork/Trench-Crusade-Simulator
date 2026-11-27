class_name DataReader
extends RefCounted
## Reads the fields of a command given as plain data (brief 015: commands
## cross the network as dictionaries of basic values). Every read checks the
## type and a sane range; the first problem is kept in `error` and later
## reads return defaults, so a from_data() reads its fields and checks `error`
## once at the end. Nothing here ever makes an object from the data.

## The longest string field and the longest list a command may carry.
const MAX_STRING: int = 128
const MAX_LIST: int = 1024
## Ids, counts and slots stay well inside this.
const MAX_INT: int = 0xFFFFFFFF
## Positions and distances (inches) stay inside this.
const MAX_FLOAT: float = 100_000.0

var data: Dictionary
var rules: Ruleset
var error: String = ""


func _init(p_data: Dictionary, p_rules: Ruleset = null) -> void:
	data = p_data
	rules = p_rules


func ok() -> bool:
	return error == ""


func _fail(key: String, what: String) -> void:
	if error == "":
		error = "Field \"%s\": %s." % [key, what]


func _field(key: String) -> Variant:
	if not data.has(key):
		_fail(key, "missing")
		return null
	return data[key]


static func _is_whole(value: Variant) -> bool:
	if value is int:
		return absi(value) <= MAX_INT
	if value is float:
		var number: float = value
		return is_finite(number) and number == floorf(number) and absf(number) <= MAX_INT
	return false


static func _is_number(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and is_finite(value) and absf(value) <= MAX_FLOAT


func int_of(key: String, low: int = -MAX_INT, high: int = MAX_INT) -> int:
	var value: Variant = _field(key)
	if value == null:
		return 0
	if not _is_whole(value):
		_fail(key, "must be a whole number")
		return 0
	var number: int = int(value)
	if number < low or number > high:
		_fail(key, "must be between %d and %d" % [low, high])
		return 0
	return number


func float_of(key: String) -> float:
	var value: Variant = _field(key)
	if value == null:
		return 0.0
	if not _is_number(value):
		_fail(key, "must be a number")
		return 0.0
	return float(value)


func bool_of(key: String) -> bool:
	var value: Variant = _field(key)
	if not value is bool:
		if value != null:
			_fail(key, "must be true or false")
		return false
	return value


func string_of(key: String) -> String:
	var value: Variant = _field(key)
	if not value is String:
		if value != null:
			_fail(key, "must be text")
		return ""
	var text: String = value
	if text.length() > MAX_STRING:
		_fail(key, "is too long")
		return ""
	return text


func vector3_of(key: String) -> Vector3:
	return _to_vector3(key, _field(key))


func _to_vector3(key: String, value: Variant) -> Vector3:
	if value == null:
		return Vector3.ZERO
	if not value is Array or (value as Array).size() != 3:
		_fail(key, "must be a list of three numbers")
		return Vector3.ZERO
	var list: Array = value
	for each: Variant in list:
		if not _is_number(each):
			_fail(key, "must be a list of three numbers")
			return Vector3.ZERO
	return Vector3(float(list[0]), float(list[1]), float(list[2]))


func vector2_of(key: String) -> Vector2:
	var value: Variant = _field(key)
	if value == null:
		return Vector2.ZERO
	if not value is Array or (value as Array).size() != 2 or not _is_number(value[0]) or not _is_number(value[1]):
		_fail(key, "must be a list of two numbers")
		return Vector2.ZERO
	return Vector2(float(value[0]), float(value[1]))


func _list(key: String) -> Array:
	var value: Variant = _field(key)
	if value == null:
		return []
	if not value is Array:
		_fail(key, "must be a list")
		return []
	if (value as Array).size() > MAX_LIST:
		_fail(key, "has too many entries")
		return []
	return value


func ints_of(key: String) -> Array[int]:
	var result: Array[int] = []
	for each: Variant in _list(key):
		if not _is_whole(each):
			_fail(key, "must be a list of whole numbers")
			return []
		result.append(int(each))
	return result


func vector3s_of(key: String) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for each: Variant in _list(key):
		result.append(_to_vector3(key, each))
		if error != "":
			return []
	return result


func strings_of(key: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for each: Variant in _list(key):
		if not each is String or (each as String).length() > MAX_STRING:
			_fail(key, "must be a list of short texts")
			return []
		result.append(StringName(each as String))
	return result


## A dictionary field (kept as it is; the caller reads it with its own checks).
func dict_of(key: String) -> Dictionary:
	var value: Variant = _field(key)
	if not value is Dictionary:
		if value != null:
			_fail(key, "must be an object")
		return {}
	return value


## A list of dictionaries.
func dicts_of(key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for each: Variant in _list(key):
		if not each is Dictionary:
			_fail(key, "must be a list of objects")
			return []
		result.append(each)
	return result


## `value` as a plain list for to_data().
static func vec3(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


static func vec3s(values: Array[Vector3]) -> Array:
	var result: Array = []
	for value: Vector3 in values:
		result.append(vec3(value))
	return result


static func names(values: Array[StringName]) -> Array:
	var result: Array = []
	for value: StringName in values:
		result.append(String(value))
	return result
