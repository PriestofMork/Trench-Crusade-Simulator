class_name VpRegistry
extends RefCounted
## Every VP source the game knows, by name (ruling 3 of brief 012). Each is
## its own file under core/match/vp/; adding one is a new file plus a line in
## _build(). Scenarios list sources by name; an unknown name is refused.

static var _standard: VpRegistry = null

var _factories: Dictionary[StringName, Callable] = {}


## The sources of this game (built once; never changed by callers).
static func standard() -> VpRegistry:
	if _standard == null:
		_standard = VpRegistry.new()
		_standard._build()
	return _standard


func _build() -> void:
	add(&"objective_control", func() -> VpSource: return ObjectiveControlVp.new())
	add(&"sniper", func() -> VpSource: return SniperDeed.new())
	add(&"lord_of_war", func() -> VpSource: return LordOfWarDeed.new())
	add(&"cast_them_down", func() -> VpSource: return CastThemDownDeed.new())
	add(&"bloodletting", func() -> VpSource: return BloodlettingDeed.new())
	add(&"hold_your_ground", func() -> VpSource: return HoldYourGroundDeed.new())
	add(&"suicidal_bravery", func() -> VpSource: return SuicidalBraveryDeed.new())
	add(&"resist_and_bite", func() -> VpSource: return ResistAndBiteDeed.new())
	# Brief 026: random scenarios' victory conditions and glorious deeds.
	add(&"attritional", func() -> VpSource: return AttritionalVp.new())
	add(&"take_and_hold", func() -> VpSource: return TakeAndHoldVp.new())
	add(&"risk_it_all", func() -> VpSource: return RiskItAllDeed.new())
	add(&"live_dangerously", func() -> VpSource: return LiveDangerouslyDeed.new())
	add(&"killer_instinct", func() -> VpSource: return CountOutOfActionDeed.new("Killer Instinct", 2, Attacks.MELEE))
	add(&"no_escape", func() -> VpSource: return NoEscapeDeed.new())
	add(&"show_of_mercy", func() -> VpSource: return ShowOfMercyDeed.new())
	add(&"reaper", func() -> VpSource: return CountOutOfActionDeed.new("Reaper", 3))
	add(&"sharpshooter", func() -> VpSource: return SharpshooterDeed.new())
	add(&"feigned_retreat", func() -> VpSource: return FeignedRetreatDeed.new())
	add(&"fickle_luck", func() -> VpSource: return FickleLuckDeed.new())
	add(&"head_hunter", func() -> VpSource: return CountOutOfActionDeed.new("Head Hunter", 2, Attacks.RANGED))


## Registers `factory` (returning a new VpSource) under `id`.
func add(id: StringName, factory: Callable) -> void:
	_factories[id] = factory


func has(id: StringName) -> bool:
	return _factories.has(id)


## A new, unconfigured source of name `id`, or null if unknown.
func create(id: StringName) -> VpSource:
	if not _factories.has(id):
		return null
	var source: VpSource = _factories[id].call()
	source.id = id
	return source


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_factories.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result
