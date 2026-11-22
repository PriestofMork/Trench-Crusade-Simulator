class_name NotImplemented
extends RefCounted
## What a unit or item has that the game does not implement yet (ruling 2 of
## brief 013): imported from the published data so it can be shown greyed in
## the model panel, never applied. Data: "not_implemented": [{"kind":
## "ability", "id": "hold_your_fire", "name": "Hold Your Fire!", "text":
## "..."}, {"kind": "keyword", "id": "blast", "name": "BLAST (3)"}]. A weapon
## with a not-implemented keyword cannot be used for attacks
## (Weapon.unusable_reason()).

const ABILITY: String = "ability"
const KEYWORD: String = "keyword"
## Marks a refused list (parse() returns [{ERROR: true}]).
const ERROR: String = "__error"


## The entries of `data`, each with "kind", "id", "name" and "text"; on a
## refusal, the reason (naming `source`) is added to `errors` and the result
## is one entry with ERROR.
static func parse(data: Variant, source: String, errors: PackedStringArray) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if data == null:
		return result
	if not data is Array:
		errors.append("%s: \"not_implemented\" must be a list." % source)
		return [{ERROR: true}]
	for raw: Variant in data:
		if not raw is Dictionary or not (raw as Dictionary).has("name"):
			errors.append("%s: a not-implemented entry needs at least a \"name\", got %s." % [source, str(raw)])
			return [{ERROR: true}]
		var kind: String = String(raw.get("kind", ABILITY))
		if kind != ABILITY and kind != KEYWORD:
			errors.append("%s: a not-implemented entry's \"kind\" is \"ability\" or \"keyword\", not \"%s\"." % [source, kind])
			return [{ERROR: true}]
		result.append({
			"kind": kind, "id": String(raw.get("id", "")), "name": String(raw["name"]), "text": String(raw.get("text", "")),
		})
	return result
