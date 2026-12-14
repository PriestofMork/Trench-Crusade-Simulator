class_name RandomParts
extends RefCounted
## The parts a random scenario is rolled from (brief 026;
## docs/rules/random-scenarios.md), read from data/scenarios/random/parts.json:
## the six deployments, the three battlefield types, the six victory
## conditions (only some built) and the two groups of glorious deeds. Each
## part is a dictionary as in the file. Read once; never changed.

const PATH: String = "res://data/scenarios/random/parts.json"
## The parts of a scenario, as RandomSetup keeps them and commands carry them.
const DEPLOYMENT: String = "deployment"
const BATTLEFIELD: String = "battlefield"
const VICTORY: String = "victory"
const DEEDS: String = "deeds"
const DEED_SLOTS: int = 4
## The deed slots' groups: two from group A, then two from group B.
const SLOT_GROUPS: Array[String] = ["A", "A", "B", "B"]

static var _standard: RandomParts = null

var table: Vector2 = Vector2(48, 48)
var deployments: Array[Dictionary] = []
var battlefields: Array[Dictionary] = []
var victories: Array[Dictionary] = []
## Group name -> deed ids (VpRegistry), in d6 order.
var deed_groups: Dictionary[String, PackedStringArray] = {}


static func standard() -> RandomParts:
	if _standard == null:
		var errors: PackedStringArray = PackedStringArray()
		_standard = load_file(PATH, errors)
		if _standard == null:
			push_error("RandomParts: %s" % "; ".join(errors))
			_standard = RandomParts.new()
	return _standard


static func load_file(path: String, errors: PackedStringArray) -> RandomParts:
	var data: Variant = DataFile.read_object(path, errors)
	if data == null:
		return null
	var parts: RandomParts = RandomParts.new()
	var size: Dictionary = data.get("table", {})
	parts.table = Vector2(float(size.get("width", 48)), float(size.get("depth", 48)))
	for each: Variant in data.get("deployments", []):
		parts.deployments.append(each)
	for each: Variant in data.get("battlefields", []):
		parts.battlefields.append(each)
	for each: Variant in data.get("victory_conditions", []):
		parts.victories.append(each)
	var groups: Dictionary = data.get("deeds", {})
	for group: Variant in groups:
		parts.deed_groups[String(group)] = PackedStringArray(groups[group])
	return parts


## The empty parts: nothing chosen yet.
static func empty() -> Dictionary:
	return {DEPLOYMENT: "", BATTLEFIELD: "", VICTORY: "", DEEDS: ["", "", "", ""]}


## Whether every part of `parts` is chosen.
static func complete(parts: Dictionary) -> bool:
	if String(parts.get(DEPLOYMENT, "")) == "" or String(parts.get(BATTLEFIELD, "")) == "" or String(parts.get(VICTORY, "")) == "":
		return false
	for deed: Variant in parts.get(DEEDS, []):
		if String(deed) == "":
			return false
	return (parts.get(DEEDS, []) as Array).size() == DEED_SLOTS


func deployment(id: String) -> Dictionary:
	return _find(deployments, id)


func battlefield(id: String) -> Dictionary:
	return _find(battlefields, id)


func victory(id: String) -> Dictionary:
	return _find(victories, id)


## The deployment, victory condition or battlefield with d6 result `roll`.
func deployment_rolled(roll: int) -> Dictionary:
	return _rolled(deployments, roll)


func victory_rolled(roll: int) -> Dictionary:
	return _rolled(victories, roll)


func battlefield_rolled(roll: int) -> Dictionary:
	return _rolled(battlefields, roll)


## Deed of `group` for d6 result `roll` ("" if none).
func deed_rolled(group: String, roll: int) -> String:
	var list: PackedStringArray = deed_groups.get(group, PackedStringArray())
	return list[roll - 1] if roll >= 1 and roll <= list.size() else ""


## Why victory condition `victory_id` cannot be played with deployment
## `deployment_id` ("" if it can: also when either is not chosen yet).
func ban_reason(deployment_id: String, victory_id: String) -> String:
	var v: Dictionary = victory(victory_id)
	if v.is_empty() or deployment_id == "":
		return ""
	if (v.get("banned_with", []) as Array).has(deployment_id):
		return "%s cannot be played with %s." % [v["name"], deployment(deployment_id).get("name", deployment_id)]
	return ""


## Why `parts` are not a scenario that can be played, or "".
func parts_error(parts: Dictionary) -> String:
	if not complete(parts):
		return "Every part must be rolled or chosen first."
	if deployment(String(parts[DEPLOYMENT])).is_empty():
		return "No deployment '%s'." % String(parts[DEPLOYMENT]).left(40)
	if battlefield(String(parts[BATTLEFIELD])).is_empty():
		return "No battlefield type '%s'." % String(parts[BATTLEFIELD]).left(40)
	var v: Dictionary = victory(String(parts[VICTORY]))
	if v.is_empty():
		return "No victory condition '%s'." % String(parts[VICTORY]).left(40)
	if not bool(v.get("built", false)):
		return "%s is not built yet (brief 027)." % v["name"]
	var ban: String = ban_reason(String(parts[DEPLOYMENT]), String(parts[VICTORY]))
	if ban != "":
		return ban
	var deeds: Array = parts[DEEDS]
	for i: int in DEED_SLOTS:
		var id: String = String(deeds[i])
		if not deed_groups.get(SLOT_GROUPS[i], PackedStringArray()).has(id):
			return "Glorious deed %d must be one of group %s." % [i + 1, SLOT_GROUPS[i]]
		if deeds.find(id) != i:
			return "The four glorious deeds must all differ."
	return ""


## A part's name for display ("" stays "").
func name_of(part: String, id: String) -> String:
	if id == "":
		return ""
	match part:
		DEPLOYMENT:
			return String(deployment(id).get("name", id))
		BATTLEFIELD:
			return String(battlefield(id).get("name", id))
		VICTORY:
			return String(victory(id).get("name", id))
	var deed: VpSource = VpRegistry.standard().create(StringName(id))
	return deed.label if deed != null else id


static func _find(list: Array[Dictionary], id: String) -> Dictionary:
	for each: Dictionary in list:
		if String(each.get("id", "")) == id:
			return each
	return {}


static func _rolled(list: Array[Dictionary], roll: int) -> Dictionary:
	for each: Dictionary in list:
		var d6: Variant = each.get("d6")
		if (d6 is Array and (d6 as Array).has(float(roll))) or (d6 is Array and (d6 as Array).has(roll)) or (not d6 is Array and int(d6) == roll):
			return each
	return {}
