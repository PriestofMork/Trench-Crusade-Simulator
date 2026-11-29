class_name InjuryResultReaction
extends RollReaction
## Applies an injury roll's result to its target (docs/rules/attacks.md,
## Injury roll; rulings 1 to 4 of brief 006). The results are a data table
## (core_rules.json, "injury_results"): for each band of totals, how many
## blood markers are placed, and whether the target goes Down or is taken
## Out of Action. A Down result on a model already Down places
## `down_on_down_blood` extra blood markers instead. Markers stop at the cap.
## Going Down or Out of Action during the model's own activation ends it.
##
## One hook (brief 010b, rulings 5, 7 and 8): the result a band gives is then
## offered to the target's model keywords (Keywords.convert_injury()), which
## may make it another result (GOLEM, TOUGH: Out of Action becomes Down). A
## converted result is applied as that result's band (the first band of the
## table giving it), with everything that band does: a Down result places
## its blood marker, Down on Down its extra one, and goes through the one
## Down step (the ledge roll, the activation ending if it is the model's own).


## A band's min when it has no lower end (a total below 2 after Armour).
const NO_LOWER_END: int = -1000

## What a band's result is, for the result converters.
const NONE: StringName = &"none"
const BLOOD: StringName = &"blood"
const DOWN: StringName = &"down"
const OUT_OF_ACTION: StringName = &"out_of_action"


## One band of the table: totals min..max (max -1: no upper end).
class Band:
	extends RefCounted
	var min_total: int
	var max_total: int
	var blood: int
	var down: bool
	var out_of_action: bool

	func _init(p_min: int, p_max: int, p_blood: int, p_down: bool, p_out: bool) -> void:
		min_total = p_min
		max_total = p_max
		blood = p_blood
		down = p_down
		out_of_action = p_out

	func covers(total: int) -> bool:
		return total >= min_total and (max_total < 0 or total <= max_total)

	## NONE, BLOOD, DOWN or OUT_OF_ACTION.
	func outcome() -> StringName:
		if out_of_action:
			return OUT_OF_ACTION
		if down:
			return DOWN
		return BLOOD if blood > 0 else NONE


var bands: Array[Band] = []
var down_on_down_blood: int = 1


func _init(p_bands: Array[Band], p_down_on_down_blood: int) -> void:
	id = &"injury_result"
	bands = p_bands
	down_on_down_blood = p_down_on_down_blood


## The band for a total, or null if the table has none.
func band_for(total: int) -> Band:
	for band: Band in bands:
		if band.covers(total):
			return band
	return null


## The first band giving `outcome`, or null.
func band_of(outcome: StringName) -> Band:
	for band: Band in bands:
		if band.outcome() == outcome:
			return band
	return null


## "Out of Action", "Down", "blood marker", "no effect".
static func outcome_label(outcome: StringName) -> String:
	match outcome:
		OUT_OF_ACTION:
			return "Out of Action"
		DOWN:
			return "Down"
		BLOOD:
			return "blood marker"
	return "no effect"


func react(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var request: RollRequest = result.request
	if request.kind != RollRequest.Kind.INJURY:
		return
	var target: ModelState = state.get_model(request.target_id)
	if target == null or not target.on_table():
		return
	var band: Band = band_for(result.total)
	if band == null:
		return
	var converted_text: String = ""
	var conversion: Array = Keywords.convert_injury(state, target, result, band.outcome())
	if conversion[1] != null and band_of(conversion[0]) != null:
		var by: Keyword = conversion[1]
		converted_text = by.converted_text(band.outcome(), conversion[0])
		band = band_of(conversion[0])
	# Then the target's abilities, on the result so far: conversions stack
	# (Steadfast: Down becomes a minor hit, also after TOUGH or GOLEM made
	# an Out of Action a Down).
	var by_ability: Array = Abilities.convert_injury(state, target, result, band.outcome())
	if by_ability[1] != null and band_of(by_ability[0]) != null:
		var ability: Ability = by_ability[1]
		var text: String = "%s: %s becomes %s" % [ability.label, outcome_label(band.outcome()), outcome_label(by_ability[0])]
		converted_text = text if converted_text == "" else "%s; %s" % [converted_text, text]
		band = band_of(by_ability[0])
	var parts: PackedStringArray = PackedStringArray()
	var blood: int = band.blood
	var went_down: bool = false
	if band.down and not band.out_of_action:
		if target.down:
			blood += down_on_down_blood
			parts.append("already Down")
		else:
			went_down = true
	var before: int = target.marker_count(Markers.BLOOD)
	if blood > 0 and not band.out_of_action:
		target.set_markers(Markers.BLOOD, before + blood)
		var placed: int = target.marker_count(Markers.BLOOD) - before
		var text: String = "%d blood marker%s" % [placed, "" if placed == 1 else "s"]
		if placed < blood:
			text += " (at the cap of %d)" % Markers.CAP
		parts.insert(0, text)
	if band.out_of_action:
		parts.append("Out of Action")
	elif went_down:
		parts.append("goes Down")
	if parts.is_empty():
		parts.append("no effect")
	var summary: String = ", ".join(parts)
	var data: Dictionary = {
		"text": "Model %d: %s" % [target.id, summary], "short": summary.left(1).to_upper() + summary.substr(1),
		"blood": target.marker_count(Markers.BLOOD) - before, "down": went_down, "out_of_action": band.out_of_action,
		"blood_before": before, "blood_after": target.marker_count(Markers.BLOOD),
	}
	# Who caused it (brief 012, glorious deeds): the attack, or a fall it caused.
	var cause: Dictionary = Cause.of_request(request)
	data.merge(cause)
	if converted_text != "":
		data["converted"] = converted_text
		data["text"] = "Model %d: %s; %s" % [target.id, converted_text, summary]
	events.append(GameEvent.new(GameEvent.Kind.INJURY_APPLIED, target.player, target.id, data))
	if band.out_of_action:
		TurnFlow.take_out_of_action(state, target, events, cause)
	elif went_down:
		# Through the one Down step: the ledge roll first if there is a ledge
		# (not for the injury roll of a ledge roll's own fall).
		GoingDown.result(state, target, events, Callable(), not request.context.get(LedgeRoll.NO_LEDGE_ROLL, false), cause)
