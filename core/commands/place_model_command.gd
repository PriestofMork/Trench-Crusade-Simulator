class_name PlaceModelCommand
extends Command
## Adds a model to the table. Rejected unless it stands somewhere a move could
## end (see HeightField.stoppable(): on a floor, half the base supported,
## headroom, no overlap with terrain), or if its cylinder would overlap another
## model's or its base reach past the table edge. Touching is allowed.
##
## A model is a unit plus the items it carries (ruling 5 of brief 011:
## for_unit()): its base, Movement and the rest of its profile come from the
## unit (Unit.profile()), and it is refused if the unit is unknown or the items
## are not a loadout the unit may have (Unit.loadout_error()). Tests may still
## give a profile directly (the constructor).

const EPSILON: float = 0.0001

var player: int
var position: Vector3
var base_mm: int
## Movement characteristic, inches.
var movement: float
## The rest of the profile and the weapons (brief 009), or null for none
## (no weapons, Ranged, Melee and Armour 0). Its Movement is `movement`.
var profile: Profile = null
## Markers it is placed with, by kind (a test table's model with blood
## markers; brief 010b), each 0..Markers.CAP.
var markers: Dictionary = {}
## The unit (UnitCatalog) and the items it takes on top of its pre-equipped
## ones (ItemCatalog), or &"" for a model given its profile directly.
var unit_id: StringName = &""
var item_ids: Array[StringName] = []
## Upgrades of the unit it takes (brief 023: "trench_mole").
var upgrade_ids: Array[StringName] = []
## Brief 024: which weapon each ammunition it carries goes on (ammunition
## item id -> weapon item id; Ammunition).
var ammunition: Dictionary = {}
## Id of the placed model, set by apply().
var placed_model_id: int = -1


func _init(
	p_player: int, p_position: Vector3, p_base_mm: int, p_movement: float = 6.0, p_profile: Profile = null
) -> void:
	player = p_player
	position = p_position
	base_mm = p_base_mm
	movement = p_movement
	if p_profile != null:
		profile = p_profile.copy()
		profile.movement = p_movement


## A model of unit `p_unit_id` carrying `p_items` (ruling 5 of brief 011).
static func for_unit(p_player: int, p_position: Vector3, p_unit_id: StringName, p_items: Array[StringName] = []) -> PlaceModelCommand:
	var command: PlaceModelCommand = PlaceModelCommand.new(p_player, p_position, 32)
	command.unit_id = p_unit_id
	command.item_ids = p_items.duplicate()
	return command


func validate(state: GameState) -> String:
	if unit_id != &"":
		var unit: Unit = state.rules.units.get_unit(unit_id)
		if unit == null:
			return "Unknown unit '%s'." % unit_id
		var loadout: String = unit.loadout_error(item_ids, state.rules.items)
		if loadout != "":
			return "%s: %s" % [unit.name, loadout]
		# Everything about the model comes from its unit and items.
		base_mm = unit.base_for(item_ids, state.rules.items)
		movement = unit.movement
		var upgrade_error: String = unit.upgrades_error(upgrade_ids)
		if upgrade_error != "":
			return "%s: %s" % [unit.name, upgrade_error]
		var ammo_error: String = Ammunition.assignment_error(ammunition, unit.pre_equipped + item_ids, state.rules.items)
		if ammo_error != "":
			return "%s: %s" % [unit.name, ammo_error]
		profile = unit.profile(item_ids, state.rules.items, upgrade_ids, ammunition)
	if player != 0 and player != 1:
		return "Player must be 0 or 1, got %d." % player
	if not BaseSizes.is_known(base_mm):
		return "Unknown base size: %d mm." % base_mm
	if movement < 0.0:
		return "Movement must not be negative, got %s." % movement
	if profile != null:
		var profile_error: String = profile.error(state.rules.items)
		if profile_error != "":
			return profile_error

	for kind: Variant in markers:
		if not Markers.KINDS.has(StringName(String(kind))):
			return "Unknown marker kind '%s'." % kind
		if int(markers[kind]) < 0 or int(markers[kind]) > Markers.CAP:
			return "Markers must be between 0 and %d." % Markers.CAP
	var radius: float = BaseSizes.radius_inches(base_mm)
	if (
		position.x - radius < -EPSILON
		or position.z - radius < -EPSILON
		or position.x + radius > state.table_width + EPSILON
		or position.z + radius > state.table_depth + EPSILON
		or (position.y < -EPSILON and state.ground == null)
	):
		return "Base would lie outside the table."

	var height: float = BaseSizes.height_inches(base_mm)
	var field: HeightField = state.height_field()
	var at: Vector2 = Vector2(position.x, position.z)
	var standing: bool = false
	for surface: int in field.surfaces_matching(at, position.y):
		if field.stoppable(at, surface, radius, height):
			standing = true
	if not standing:
		return "The model must stand on a floor where it could end a move."
	for other: ModelState in state.models_on_table():
		if _cylinders_overlap(position, radius, height, other):
			return "Base would overlap model %d." % other.id
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	if unit_id != &"" and profile == null:
		validate(state)
	var model: ModelState = state.add_model(player, position, base_mm, movement, profile)
	for kind: Variant in markers:
		model.set_markers(StringName(String(kind)), int(markers[kind]))
	placed_model_id = model.id
	return []


static func _cylinders_overlap(
	pos: Vector3, radius: float, height: float, other: ModelState
) -> bool:
	var horizontal: float = Vector2(pos.x - other.position.x, pos.z - other.position.z).length()
	if horizontal >= radius + other.base_radius_inches() - EPSILON:
		return false
	var vertical_apart: bool = (
		pos.y + height <= other.position.y + EPSILON
		or other.position.y + other.height_inches() <= pos.y + EPSILON
	)
	return not vertical_apart


## A model given a profile directly (tests only) is sent as its base and
## Movement: the profile itself is not plain data.
func to_data() -> Dictionary:
	var marker_data: Dictionary = {}
	for kind: Variant in markers:
		marker_data[String(kind)] = int(markers[kind])
	return {
		"type": "place_model", "player": player, "position": DataReader.vec3(position), "base_mm": base_mm,
		"movement": movement, "markers": marker_data, "unit_id": String(unit_id), "item_ids": DataReader.names(item_ids),
		"upgrade_ids": DataReader.names(upgrade_ids), "ammunition": _ammunition_data(),
	}


func _ammunition_data() -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in ammunition:
		result[String(key)] = String(ammunition[key])
	return result


static func from_data(r: DataReader) -> Command:
	var command: PlaceModelCommand = PlaceModelCommand.new(r.int_of("player", 0, 1), r.vector3_of("position"), r.int_of("base_mm", 0, 1000), r.float_of("movement"))
	command.unit_id = StringName(r.string_of("unit_id"))
	command.item_ids = r.strings_of("item_ids")
	if r.data.has("upgrade_ids"):
		command.upgrade_ids = r.strings_of("upgrade_ids")
	if r.data.has("ammunition"):
		var loads: Dictionary = r.dict_of("ammunition")
		for key: Variant in loads:
			if not key is String or not loads[key] is String:
				r.error = "Field \"ammunition\": item id to item id."
				return null
			command.ammunition[StringName(key as String)] = StringName(loads[key] as String)
	var raw: Dictionary = r.dict_of("markers")
	for kind: Variant in raw:
		if not kind is String or not Markers.KINDS.has(StringName(kind as String)) or not DataReader._is_whole(raw[kind]):
			r.error = "Field \"markers\": bad marker entry."
			return null
		command.markers[StringName(kind as String)] = int(raw[kind])
	return command
