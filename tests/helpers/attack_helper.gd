class_name AttackHelper
extends RefCounted
## Test helpers for attacks (brief 009): models with profiles and weapons,
## loaded dice, and answering the marker prompts.


## Dice that come up as told: `faces` in order for each d6, `picks` for each
## random pick; the seeded generator once they run out.
class LoadedDice:
	extends Dice
	var faces: Array[int] = []
	var picks: Array[int] = []

	func _init(p_faces: Array[int] = [], p_picks: Array[int] = []) -> void:
		super(0)
		faces = p_faces.duplicate()
		picks = p_picks.duplicate()

	func roll_d6() -> int:
		if faces.is_empty():
			return super()
		return faces.pop_front()

	func pick(count: int) -> int:
		if picks.is_empty():
			return super(count)
		return picks.pop_front()


## Places a model through the command; returns its id (-1 if refused).
static func place(
	state: GameState, player: int, pos: Vector3, weapons: Array[StringName] = [&"bolt_carbine", &"hook_blade"],
	base_mm: int = 32, ranged: int = 0, melee: int = 0, armour: int = 0
) -> int:
	var command: PlaceModelCommand = PlaceModelCommand.new(
		player, pos, base_mm, 6.0, Profile.new(6.0, ranged, melee, armour, weapons)
	)
	var error: String = state.execute(command)
	if error != "":
		push_error("AttackHelper: placing at %s refused: %s" % [str(pos), error])
	return command.placed_model_id


static func piece(
	state: GameState, centre: Vector2, size: Vector3, base: float = 0.0, cover_max_base_mm: int = TerrainPiece.COVERS_EVERY_BASE
) -> TerrainPiece:
	var command: PlaceTerrainCommand = PlaceTerrainCommand.new(centre, size, 0.0, base)
	command.cover_max_base_mm = cover_max_base_mm
	var error: String = state.execute(command)
	if error != "":
		push_error("AttackHelper: piece refused: %s" % error)
	return state.terrain[state.terrain.size() - 1]


## Answers every marker prompt with nothing until none is waiting; returns
## the events of those answers.
static func spend_nothing(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	for guard: int in 20:
		var pending: PendingDecision = state.pending
		if pending == null or pending.kind != PendingDecision.Kind.ROLL_CHOICE:
			break
		var amounts: Array[int] = []
		amounts.resize(pending.choice.options.size())
		amounts.fill(0)
		var result: CommandResult = state.submit(RollChoiceCommand.new(pending.player, 0, amounts))
		if not result.ok():
			push_error("AttackHelper: %s" % result.error)
			break
		events.append_array(result.events)
	return events


static func of_kind(events: Array[GameEvent], kind: GameEvent.Kind) -> Array[GameEvent]:
	var found: Array[GameEvent] = []
	for event: GameEvent in events:
		if event.kind == kind:
			found.append(event)
	return found


## The resolved rolls among `events`, in order.
static func results(events: Array[GameEvent]) -> Array[RollResult]:
	var found: Array[RollResult] = []
	for event: GameEvent in of_kind(events, GameEvent.Kind.ROLL_RESOLVED):
		found.append(event.result)
	return found


## The sources of `modifiers`.
static func sources(modifiers: Array[RollModifier]) -> Array[StringName]:
	var found: Array[StringName] = []
	for modifier: RollModifier in modifiers:
		found.append(modifier.source)
	return found


## The standard weapons plus `extra`.
static func catalog_with(extra: Array[Weapon]) -> ItemCatalog:
	var catalog: ItemCatalog = ItemCatalog.new()
	var standard: ItemCatalog = ItemCatalog.standard()
	for id: StringName in standard.ids():
		catalog.add(standard.get_item(id))
	for weapon: Weapon in extra:
		catalog.add(weapon)
	return catalog


static func melee_weapon(id: StringName, hands: int = 1, attack_dice: int = 0, injury_dice: int = 0) -> Weapon:
	var errors: PackedStringArray = PackedStringArray()
	var tags: Array = ["MELEE", "%d-HANDED" % hands]
	if attack_dice != 0:
		tags.append("%+d DICE" % attack_dice)
	if injury_dice != 0:
		tags.append("%+d INJURY DICE" % injury_dice)
	return Weapon.parse(id, {"name": String(id).capitalize(), "tags": tags}, "test", errors)


## A unit from data (brief 011): `extra` over a plain 32 mm, Movement 6
## unit's fields; null with the reasons in `errors` if refused.
static func unit(extra: Dictionary, errors: PackedStringArray = PackedStringArray(), catalog: ItemCatalog = null) -> Unit:
	var data: Dictionary = {"name": "Test Unit", "base": 32, "movement": 6, "ranged": 0, "melee": 0, "armour": 0}
	data.merge(extra, true)
	return Unit.parse(&"test_unit", data, catalog if catalog != null else ItemCatalog.standard(), "test", errors)


## A model keyword entry (brief 010): `id` with `value` (null for none).
static func keyword(id: StringName, value: Variant = null) -> KeywordEntry:
	return KeywordEntry.new(KeywordRegistry.standard().get_keyword(id), value)


## Places a model with equipment and model keywords too; returns its id
## (-1 if refused, with the reason in `errors` if given).
static func place_full(
	state: GameState, player: int, pos: Vector3, weapons: Array[StringName], equipment: Array[StringName] = [],
	keywords: Array[KeywordEntry] = [], ranged: int = 0, melee: int = 0, armour: int = 0, errors: PackedStringArray = PackedStringArray()
) -> int:
	var command: PlaceModelCommand = PlaceModelCommand.new(
		player, pos, 32, 6.0, Profile.new(6.0, ranged, melee, armour, weapons, equipment, keywords)
	)
	var error: String = state.execute(command)
	if error != "":
		errors.append(error)
	return command.placed_model_id


## A weapon from data as a weapon file would give it (push_error if refused).
static func weapon(id: StringName, data: Dictionary) -> Weapon:
	var errors: PackedStringArray = PackedStringArray()
	var made: Weapon = Weapon.parse(id, data, "test", errors)
	if made == null:
		push_error("AttackHelper: %s" % ", ".join(errors))
	return made


## The rolls of `kind` among `events`.
static func rolls_of(events: Array[GameEvent], kind: RollRequest.Kind) -> Array[RollResult]:
	var found: Array[RollResult] = []
	for result: RollResult in results(events):
		if result.request.kind == kind:
			found.append(result)
	return found


## The modifier with `source` in `modifiers`, or null.
static func modifier(modifiers: Array[RollModifier], source: StringName) -> RollModifier:
	for entry: RollModifier in modifiers:
		if entry.source == source:
			return entry
	return null
