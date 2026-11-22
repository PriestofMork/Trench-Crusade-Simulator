class_name KeywordRegistry
extends RefCounted
## Every keyword the game knows, by id (brief 010). Each keyword is its own
## file under core/keywords/; adding one is a new file plus a line in
## _build(). Data lists keywords by id (weapons and equipment in their files,
## models in table data); an unknown id, a keyword on the wrong kind of
## holder, or a bad value is refused with a clear error.
##
## Model keywords (core/keywords/model/) share the registry: STRONG and
## NEGATE (brief 010), BLESSED, DEMONIC, FEAR, GOLEM, REGENERATE, TOUGH and
## SKIRMISHER (brief 010b), LEADER and INFILTRATOR (brief 012).

static var _standard: KeywordRegistry = null

var _keywords: Dictionary[StringName, Keyword] = {}


## The keywords of this game (built once; never changed by callers).
static func standard() -> KeywordRegistry:
	if _standard == null:
		_standard = KeywordRegistry.new()
		_standard._build()
	return _standard


## The label of keyword `id` ("Armour Piercing"), or the id itself if unknown.
static func label_of(id: StringName) -> String:
	var keyword: Keyword = standard().get_keyword(id)
	return keyword.label if keyword != null else String(id)


func _build() -> void:
	# Weapon and equipment keywords.
	for keyword: Keyword in [
		ArmourPiercingKeyword.new(), IgnoreArmourKeyword.new(), AssaultKeyword.new(), AutomaticKeyword.new(),
		BlockKeyword.new(), CleaveKeyword.new(), CriticalKeyword.new(), CumbersomeKeyword.new(), DeadlyKeyword.new(),
		FireKeyword.new(), GasKeyword.new(), ShrapnelKeyword.new(), FlamethrowerKeyword.new(), HeavyKeyword.new(),
		PistolKeyword.new(), ReloadKeyword.new(), RiskyKeyword.new(), ShotgunKeyword.new(), HeldKeyword.new(),
		IgnoreLongRangeKeyword.new(), DiceKeyword.new(), InjuryDiceKeyword.new(), InjuryModifierKeyword.new(),
		IgnoreCoverKeyword.new(), GrenadeKeyword.new(), ShieldComboKeyword.new(), BayonetLugKeyword.new(),
		ConsumableKeyword.new(),
	]:
		add(keyword)
	# Model keywords.
	for keyword: Keyword in [
		StrongKeyword.new(), NegateKeyword.new(), BlessedKeyword.new(), DemonicKeyword.new(), FearKeyword.new(),
		GolemKeyword.new(), RegenerateKeyword.new(), ToughKeyword.new(), SkirmisherKeyword.new(),
		LeaderKeyword.new(), InfiltratorKeyword.new(), CoverKeyword.new(),
	]:
		add(keyword)


func add(keyword: Keyword) -> void:
	_keywords[keyword.id] = keyword


func get_keyword(id: StringName) -> Keyword:
	return _keywords.get(id)


func has(id: StringName) -> bool:
	return _keywords.has(id)


func all() -> Array[Keyword]:
	var result: Array[Keyword] = []
	for id: StringName in ids():
		result.append(_keywords[id])
	return result


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_keywords.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## Registers every keyword's rules in `rules` (Keyword.install()).
func install(rules: Ruleset) -> void:
	for keyword: Keyword in all():
		keyword.install(rules)


## The keyword list of data: a list whose entries are names ("assault") or
## one-key objects ({"automatic": 3}), or one object ({"assault": true,
## "automatic": 3}). `holder` is where it is listed, `kind` the item's kind
## (ignored for a model). Null, with the reasons naming `source` added to
## `errors`, if anything is refused.
func parse(data: Variant, holder: Keyword.Holder, kind: int, source: String, errors: PackedStringArray) -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	var pairs: Array = []
	if data == null:
		return result
	if data is Dictionary:
		for key: Variant in data:
			pairs.append([String(key), data[key]])
	elif data is Array:
		for item: Variant in data:
			if item is String or item is StringName:
				pairs.append([String(item), true])
			elif item is Dictionary and (item as Dictionary).size() == 1:
				var key: Variant = (item as Dictionary).keys()[0]
				pairs.append([String(key), item[key]])
			else:
				errors.append("%s: a keyword entry must be a name or {\"name\": value}, got %s." % [source, str(item)])
				return []
	else:
		errors.append("%s: \"keywords\" must be a list or an object." % source)
		return []
	var seen: Array[StringName] = []
	for pair: Array in pairs:
		var entry: KeywordEntry = _entry(StringName(pair[0]), pair[1], holder, kind, source, errors)
		if entry == null:
			return []
		if seen.has(entry.id()):
			errors.append("%s: keyword '%s' is listed twice." % [source, entry.id()])
			return []
		seen.append(entry.id())
		result.append(entry)
	# A keyword that yields to another listed with it does not apply (GOLEM
	# with TOUGH, ruling 5 of brief 010b): warned about, not refused.
	for entry: KeywordEntry in result:
		for other: StringName in entry.keyword.yields_to():
			if seen.has(other):
				push_warning("%s: '%s' and '%s' together; '%s' does not apply." % [source, entry.id(), other, entry.id()])
	return result


func _entry(id: StringName, value: Variant, holder: Keyword.Holder, kind: int, source: String, errors: PackedStringArray) -> KeywordEntry:
	var keyword: Keyword = get_keyword(id)
	if keyword == null:
		errors.append("%s: unknown keyword '%s'." % [source, id])
		return null
	if keyword.holder != holder:
		errors.append("%s: '%s' is a %s keyword, not one for %s." % [
			source, id, "model" if keyword.holder == Keyword.Holder.MODEL else "weapon", "a model" if holder == Keyword.Holder.MODEL else "an item"
		])
		return null
	if holder == Keyword.Holder.ITEM and not keyword.kinds.is_empty() and not keyword.kinds.has(kind):
		errors.append("%s: '%s' cannot be on a %s." % [source, id, Weapon.kind_name(kind)])
		return null
	match keyword.value_kind:
		Keyword.Value.NONE:
			if not (value is bool and value):
				errors.append("%s: keyword '%s' takes no value; write true or just its name." % [source, id])
				return null
			return KeywordEntry.new(keyword, null)
		Keyword.Value.NUMBER:
			if not (value is int or value is float) or float(value) != floorf(float(value)) or int(value) < 1:
				errors.append("%s: keyword '%s' needs a whole number of at least 1, got %s." % [source, id, str(value)])
				return null
			return KeywordEntry.new(keyword, int(value))
		Keyword.Value.SIGNED:
			if not (value is int or value is float) or float(value) != floorf(float(value)) or int(value) == 0:
				errors.append("%s: keyword '%s' needs a whole number other than 0 (+ or -), got %s." % [source, id, str(value)])
				return null
			return KeywordEntry.new(keyword, int(value))
		Keyword.Value.KEYWORDS:
			var names: Array[StringName] = []
			var raw: Array = value if value is Array else [value]
			for name: Variant in raw:
				if not (name is String or name is StringName) or not has(StringName(name)):
					errors.append("%s: keyword '%s' names an unknown keyword '%s'." % [source, id, str(name)])
					return null
				names.append(StringName(name))
			if names.is_empty():
				errors.append("%s: keyword '%s' needs at least one keyword name." % [source, id])
				return null
			return KeywordEntry.new(keyword, names)
	return null
