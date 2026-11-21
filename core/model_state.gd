class_name ModelState
extends RefCounted
## One model on the table, as the rules see it: a vertical cylinder standing on
## its base. Plain data; changed only by commands.

var id: int
## Owning player, 0 or 1.
var player: int
## Centre of the base's underside, in inches.
var position: Vector3
## Base diameter in millimetres, as stored in data.
var base_mm: int
## Movement characteristic, inches.
var movement: float
## Ranged and Melee characteristics: plus or minus dice on its ranged and
## melee attack rolls (ruling 1 of brief 009).
var ranged: int = 0
var melee: int = 0
## Taken off the total of injury rolls against it, at most 3 (ArmourModifier).
var armour: int = 0
## Its weapons, by id (WeaponCatalog), in profile order. An index into this
## list is a weapon slot (a model may carry two of the same weapon).
var weapons: Array[StringName] = []
## Its equipment (shields), by id (WeaponCatalog; brief 010). Not weapon slots.
var equipment: Array[StringName] = []
## Its model keywords (STRONG, NEGATE; brief 010), as data gave them. The
## ones that apply are active_keywords().
var keywords: Array[KeywordEntry] = []
## Model keywords whose once-a-game effect it has used (TOUGH; ruling 7 of
## brief 010b), by id. Undo snapshots copy it.
var spent_keywords: Array[StringName] = []
## Hands for melee weapons and for ranged weapons (ruling 18 of brief 010).
var melee_hands: int = Profile.HANDS
var ranged_hands: int = Profile.HANDS
## Whether the model is Down (docs/rules/markers.md).
var down: bool = false
## Taken Out of Action (ruling 3 of brief 006): off the table for good. It no
## longer activates, blocks or counts as standing; its record stays here.
var out_of_action: bool = false
## Marker counts by kind (see Markers); kinds not present count as 0.
var markers: Dictionary[StringName, int] = {}


func _init(
	p_id: int, p_player: int, p_position: Vector3, p_base_mm: int, p_movement: float = 6.0
) -> void:
	id = p_id
	player = p_player
	position = p_position
	base_mm = p_base_mm
	movement = p_movement


## Whether the model is still on the table (not Out of Action).
func on_table() -> bool:
	return not out_of_action


## Copies the characteristics and weapons of `profile` (set-up only).
func set_profile(profile: Profile) -> void:
	movement = profile.movement
	ranged = profile.ranged
	melee = profile.melee
	armour = profile.armour
	weapons = profile.weapons.duplicate()
	equipment = profile.equipment.duplicate()
	keywords = profile.keywords.duplicate()
	melee_hands = profile.melee_hands
	ranged_hands = profile.ranged_hands


## Its profile as it stands (for snapshots).
func to_profile() -> Profile:
	return Profile.new(movement, ranged, melee, armour, weapons, equipment, keywords, melee_hands, ranged_hands)


## Whether the model ignores keyword `id` (NEGATE (X), ruling 25 of brief 010;
## STRONG has NEGATE HEAVY): asked of its own keywords.
func negates(id: StringName) -> bool:
	for entry: KeywordEntry in active_keywords():
		if entry.keyword.negated(entry.value).has(id):
			return true
	return false


## Its model keywords that apply: all of them but one that yields to another
## it also has (GOLEM with TOUGH; ruling 5 of brief 010b).
func active_keywords() -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	for entry: KeywordEntry in keywords:
		var yields: bool = false
		for other: StringName in entry.keyword.yields_to():
			if has_keyword_listed(other):
				yields = true
		if not yields:
			result.append(entry)
	return result


## Whether data lists model keyword `id` for it (whether or not it applies).
func has_keyword_listed(id: StringName) -> bool:
	for entry: KeywordEntry in keywords:
		if entry.id() == id:
			return true
	return false


## The entry of model keyword `id` if it applies, or null.
func keyword_entry(id: StringName) -> KeywordEntry:
	for entry: KeywordEntry in active_keywords():
		if entry.id() == id:
			return entry
	return null


## The weapon in `slot`, or null.
func weapon_in(catalog: WeaponCatalog, slot: int) -> Weapon:
	if slot < 0 or slot >= weapons.size():
		return null
	return catalog.get_weapon(weapons[slot])


## The slots of its weapons of `kind`, in profile order: RANGED gives the
## weapons used with the Shoot action (ranged weapons and grenades), MELEE
## the melee weapons and those that count as one (a PISTOL; Keywords).
func weapon_slots(catalog: WeaponCatalog, kind: Weapon.Kind) -> Array[int]:
	var slots: Array[int] = []
	for slot: int in weapons.size():
		var weapon: Weapon = catalog.get_weapon(weapons[slot])
		if weapon == null:
			continue
		var counts: bool = weapon.kind == kind
		if kind == Weapon.Kind.RANGED:
			counts = weapon.is_ranged()
		elif kind == Weapon.Kind.MELEE:
			counts = Keywords.counts_as_melee(weapon, self)
		if counts:
			slots.append(slot)
	return slots


func base_diameter_inches() -> float:
	return BaseSizes.mm_to_inches(base_mm)


func base_radius_inches() -> float:
	return base_diameter_inches() / 2.0


func height_inches() -> float:
	return BaseSizes.height_inches(base_mm)


func marker_count(kind: StringName) -> int:
	return markers.get(kind, 0)


## Only for commands and rules: sets a marker count, clamped to 0..Markers.CAP.
func set_markers(kind: StringName, count: int) -> void:
	markers[kind] = clampi(count, 0, Markers.CAP)
