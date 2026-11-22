class_name AbilityRegistry
extends RefCounted
## Every ability the game knows, by id (ruling 6 of brief 011). Each ability
## is its own file under core/abilities/; adding one is a new file plus a
## line in _build(). Units list abilities by id; an unknown id is refused
## with a clear error.

static var _standard: AbilityRegistry = null

var _abilities: Dictionary[StringName, Ability] = {}


## The abilities of this game (built once; never changed by callers).
static func standard() -> AbilityRegistry:
	if _standard == null:
		_standard = AbilityRegistry.new()
		_standard._build()
	return _standard


func _build() -> void:
	for ability: Ability in [
		AimAbility.new(), AgileAbility.new(), BlessedStigmataAbility.new(),
		# Brief 013 (New Antioch).
		AbsoluteFaithAbility.new(), OnwardChristianSoldiersAbility.new(), GodIsWithUsAbility.new(),
		ShockChargeAbility.new(), AssaultDrillAbility.new(), FinishTheFallenAbility.new(), ExpertMedicAbility.new(),
		TreatAbility.new(), RopesAndPitonsAbility.new(), FanfareAbility.new(), InuredToPainAbility.new(),
		BullsEyeAbility.new(), LiquidFireAbility.new(), AlloyShotAbility.new(), FocusedFireAbility.new(),
		QuickBurstsAbility.new(), SteadfastAbility.new(), BulkyAbility.new(),
	]:
		add(ability)


func add(ability: Ability) -> void:
	_abilities[ability.id] = ability


func get_ability(id: StringName) -> Ability:
	return _abilities.get(id)


func has(id: StringName) -> bool:
	return _abilities.has(id)


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_abilities.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## Registers every ability's rules in `rules` (Ability.install()).
func install(rules: Ruleset) -> void:
	for id: StringName in ids():
		_abilities[id].install(rules)


## The abilities of a unit's data: a list of ids. Empty, with the reasons
## naming `source` added to `errors`, if anything is refused.
func parse(data: Variant, source: String, errors: PackedStringArray) -> Array[Ability]:
	var result: Array[Ability] = []
	if data == null:
		return result
	if not data is Array:
		errors.append("%s: \"abilities\" must be a list of ability ids." % source)
		return []
	for item: Variant in data:
		if not (item is String or item is StringName):
			errors.append("%s: an ability must be named by its id, got %s." % [source, str(item)])
			return []
		var ability: Ability = get_ability(StringName(item))
		if ability == null:
			errors.append("%s: unknown ability '%s'." % [source, item])
			return []
		if result.has(ability):
			errors.append("%s: ability '%s' is listed twice." % [source, item])
			return []
		result.append(ability)
	return result
