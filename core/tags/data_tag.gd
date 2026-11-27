class_name DataTag
extends RefCounted
## One tag as written in data (brief 013b, ruling 3): "NAME", "NAME(X)" or
## "+X NAME" / "-X NAME". Case does not matter; spaces around the brackets
## do not either ("AUTOMATIC (3)"). The value in brackets is a number
## ("RANGED(24)", "BLAST(2\")": an inch mark is dropped) or a list of names
## ("NEGATE(GAS, FEAR)"). The one parser for items and units; what a name
## means is the TagRegistry's business.

enum Form {
	## Just the name: "HEAVY".
	PLAIN,
	## A value in brackets: "AUTOMATIC(3)", "NEGATE(GAS)".
	VALUED,
	## A signed number in front: "+1 DICE", "-1 INJURY DICE".
	SIGNED,
}

## As written, trimmed.
var text: String
## The name, as TagRegistry.key() compares names ("1 HANDED", "BULLS EYE").
var key: String
var form: Form = Form.PLAIN
## PLAIN: null. SIGNED: an int. VALUED: a float when the brackets hold a
## number, else the names in them (Array of String, keys as above).
var value: Variant = null


## The tag `text` means, or null with the reason (naming `source`) added to
## `errors`.
static func parse(p_text: String, source: String, errors: PackedStringArray) -> DataTag:
	var tag: DataTag = DataTag.new()
	tag.text = p_text.strip_edges()
	var name: String = tag.text
	if tag.text.is_empty():
		errors.append("%s: an empty tag." % source)
		return null
	var signed: RegEx = RegEx.create_from_string("^([+-])\\s*(\\d+)\\s+(.+)$")
	var valued: RegEx = RegEx.create_from_string("^([^()]+?)\\s*\\(([^()]*)\\)$")
	var match_signed: RegExMatch = signed.search(tag.text)
	var match_valued: RegExMatch = valued.search(tag.text)
	if match_signed != null:
		tag.form = Form.SIGNED
		tag.value = int(match_signed.get_string(2)) * (-1 if match_signed.get_string(1) == "-" else 1)
		name = match_signed.get_string(3)
	elif match_valued != null:
		tag.form = Form.VALUED
		name = match_valued.get_string(1)
		var inside: String = match_valued.get_string(2).replace("\"", "").replace("”", "").strip_edges()
		if inside.is_empty():
			errors.append("%s: tag '%s' has empty brackets." % [source, tag.text])
			return null
		if inside.is_valid_float():
			tag.value = float(inside)
		else:
			var names: Array[String] = []
			for part: String in inside.split(","):
				var part_key: String = TagRegistry.key(part)
				if part_key.is_empty():
					errors.append("%s: tag '%s' has an empty name in its brackets." % [source, tag.text])
					return null
				names.append(part_key)
			tag.value = names
	elif tag.text.contains("(") or tag.text.contains(")"):
		errors.append("%s: tag '%s' is not NAME, NAME(X) or +X NAME." % [source, tag.text])
		return null
	tag.key = TagRegistry.key(name)
	if tag.key.is_empty():
		errors.append("%s: tag '%s' has no name." % [source, tag.text])
		return null
	return tag


## The value as a whole number, or null if it is none (VALUED with names,
## a fraction, or PLAIN).
func whole_number() -> Variant:
	if form == Form.SIGNED:
		return value
	if form == Form.VALUED and value is float and float(value) == floorf(float(value)):
		return int(value)
	return null
