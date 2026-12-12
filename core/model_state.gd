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
## Its own Armour (its unit's), before items: total_armour() adds its armour
## item and shield (ruling 4 of brief 011); that is taken off the total of
## injury rolls against it, at most 3 (ArmourModifier).
var armour: int = 0
## Its weapons, by id (ItemCatalog), in profile order. An index into this
## list is a weapon slot (a model may carry two of the same weapon).
var weapons: Array[StringName] = []
## Its other items (armour, shields, equipment), by id (ItemCatalog; brief
## 010, 011). Not weapon slots.
var equipment: Array[StringName] = []
## Its model keywords (STRONG, NEGATE; brief 010), as data gave them. The
## ones that apply are active_keywords().
var keywords: Array[KeywordEntry] = []
## Model keywords whose once-a-game effect it has used (TOUGH; ruling 7 of
## brief 010b), by id. Undo snapshots copy it.
var spent_keywords: Array[StringName] = []
## Uses so far of its weapons with USES PER GAME (brief 014), by weapon
## slot. Undo snapshots copy it.
var item_uses: Dictionary[int, int] = {}
## The unit it is (brief 011), or null for a model given a profile directly.
var unit: Unit = null
## Its abilities (AbilityRegistry), from its unit.
var abilities: Array[Ability] = []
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
## Brief 023: COVER until it moves (Fortify, Dug In): the id of the ability
## that gave it, or &"" for none. Any move of its own clears it.
var cover_until_moved: StringName = &""
## Brief 023: a deployed piece of battlekit standing on the table as a model
## (the Field Shrine: impassable, blocks sight, a target for enemies), by its
## item id; &"" for a model. It never activates and counts for nothing a
## model counts for (Deployables).
var deployable: StringName = &""
## Brief 024, Hide: hidden from enemy ranged attacks and charges until it
## moves, charges, retreats, shoots or an enemy comes within 1.5" (Hiding).
var hidden: bool = false
## Brief 024, Law of Hell: removed from the game, which is not Out of Action.
## It is off the table and no longer counts for its warband (morale), and no
## VP or deed treats it as taken Out of Action.
var removed: bool = false


func _init(
	p_id: int, p_player: int, p_position: Vector3, p_base_mm: int, p_movement: float = 6.0
) -> void:
	id = p_id
	player = p_player
	position = p_position
	base_mm = p_base_mm
	movement = p_movement


## Whether the model is still on the table (not Out of Action, not removed
## from the game).
func on_table() -> bool:
	return not out_of_action and not removed


## Whether it is a deployed piece (a Field Shrine) rather than a model.
func is_deployable() -> bool:
	return deployable != &""


## Whether it is a model on the table that acts and counts as one (not Out
## of Action, not a deployed piece).
func is_fighter() -> bool:
	return on_table() and not is_deployable()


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
	unit = profile.unit
	abilities = profile.abilities.duplicate()


## Its profile as it stands (for snapshots).
func to_profile() -> Profile:
	var profile: Profile = Profile.new(movement, ranged, melee, armour, weapons, equipment, keywords, melee_hands, ranged_hands)
	profile.unit = unit
	profile.abilities = abilities.duplicate()
	return profile


## Its unit's name, or "" for a model given a profile directly.
func unit_name() -> String:
	return unit.name if unit != null else ""


func has_ability(ability_id: StringName) -> bool:
	for ability: Ability in abilities:
		if ability.id == ability_id:
			return true
	return false


## The items that add to its Armour (its armour item, its shield), in order.
func armour_items(catalog: ItemCatalog) -> Array[Weapon]:
	var result: Array[Weapon] = []
	for id: StringName in equipment:
		var item: Weapon = catalog.get_item(id)
		if item != null and item.adds_armour():
			result.append(item)
	return result


## Its Armour with items (ruling 4 of brief 011): its own, plus its armour
## item, plus its shield. Keywords (ARMOUR PIERCING) and the cap of 3 apply
## to this afterwards (ArmourModifier).
func total_armour(catalog: ItemCatalog) -> int:
	var total: int = armour
	for item: Weapon in armour_items(catalog):
		total += item.armour
	return total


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
func weapon_in(catalog: ItemCatalog, slot: int) -> Weapon:
	if slot < 0 or slot >= weapons.size():
		return null
	return catalog.get_item(weapons[slot])


## The slots of its weapons of `kind`, in profile order: RANGED gives the
## weapons used with the Shoot action (ranged weapons and grenades), MELEE
## the melee weapons and those that count as one (a PISTOL; Keywords).
## Weapons that cannot be used yet (Weapon.unusable_reason()) are left out.
func weapon_slots(catalog: ItemCatalog, kind: Weapon.Kind) -> Array[int]:
	var slots: Array[int] = []
	for slot: int in weapons.size():
		var weapon: Weapon = catalog.get_item(weapons[slot])
		# A weapon the game cannot use yet (a keyword not implemented) is carried, not used.
		if weapon == null or weapon.unusable_reason() != "":
			continue
		var counts: bool = weapon.kind == kind
		if kind == Weapon.Kind.RANGED:
			counts = weapon.is_ranged()
		elif kind == Weapon.Kind.MELEE:
			counts = Keywords.counts_as_melee(weapon, self)
		if counts:
			slots.append(slot)
	return slots


## How many times the weapon in `slot` has been used (USES PER GAME).
func uses_of(slot: int) -> int:
	return item_uses.get(slot, 0)


## Whether the weapon in `slot` has no uses left this game.
func spent(catalog: ItemCatalog, slot: int) -> bool:
	var weapon: Weapon = weapon_in(catalog, slot)
	return weapon != null and weapon.uses_per_game > 0 and uses_of(slot) >= weapon.uses_per_game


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
