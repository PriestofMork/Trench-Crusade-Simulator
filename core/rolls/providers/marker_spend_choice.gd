class_name MarkerSpendChoice
extends RollChoiceProvider
## Spending markers on a roll, configured by data (see
## data/rules/core_rules.json, "marker_spending"). One provider may cover
## several kinds that are spent the same way (blood and infection,
## docs/rules/markers.md): they are offered in one prompt with a count for
## each. On a success roll the markers are the rolling model's; on an injury
## roll, the target's. The marked model's owner or opponent decides, and each
## marker spent is worth `success_dice` or `injury_dice` dice.
##
## Bloodbath (docs/rules/attacks.md; ruling 12 of brief 009), when
## configured (`bloodbath`): on the injury roll of an attack (its context has
## `bloodbath.context`) the same prompt offers one more option, Bloodbath
## (0 or 1), when the target has enough of these markers: `standing` of them
## against a standing target, `down` against a Down one. Taken, that many of
## the markers spent (the first kinds first) go to the Bloodbath instead of a
## die each, and the roll keeps `kept_dice` more dice.
##
## Concentrated Attack (brief 023, Fireteams), when configured
## (`bloodbath.concentrated`): on an injury roll whose context has
## `bloodbath.concentrated_context` (Attacks.CONCENTRATED: the attacker's
## Fireteam partner hit this target earlier in the joint activation), the
## Bloodbath takes only that many markers, standing target or not.

enum Decider { OWNER, OPPONENT }

## The kinds offered, in prompt order.
var markers: Array[StringName] = []
var decider: Decider
var success_dice: int
var injury_dice: int
## {"label", "standing", "down", "kept_dice", "context"}, or empty for none.
var bloodbath: Dictionary = {}

const BLOODBATH: StringName = &"bloodbath"


func _init(
	p_id: StringName, p_markers: Array[StringName], p_decider: Decider, p_success_dice: int, p_injury_dice: int,
	p_bloodbath: Dictionary = {}
) -> void:
	id = p_id
	markers = p_markers
	decider = p_decider
	success_dice = p_success_dice
	injury_dice = p_injury_dice
	bloodbath = p_bloodbath


func offer(state: GameState, request: RollRequest) -> RollChoice:
	var marked: ModelState = _marked(state, request)
	var per_marker: int = _dice_per_marker(request)
	if marked == null or per_marker == 0:
		return null
	# An ability may forbid it (Absolute Faith; brief 013).
	if Abilities.refuses_spending(state, request, marked, id, decider == Decider.OPPONENT):
		return null
	var options: Array[RollChoice.Option] = []
	var names: PackedStringArray = PackedStringArray()
	for kind: StringName in markers:
		var count: int = marked.marker_count(kind)
		if count > 0:
			options.append(RollChoice.Option.new(kind, Markers.label(kind), count, per_marker))
			names.append(Markers.label(kind).to_lower())
	if options.is_empty():
		return null
	var player: int = marked.player if decider == Decider.OWNER else 1 - marked.player
	var label: String = "Spend %s markers of model %d (%+d die each)" % [" and ".join(names), marked.id, per_marker]
	var needed: int = bloodbath_cost(request, marked)
	var bath_label: String = String(bloodbath.get("label", "Bloodbath"))
	if needed > 0 and needed < _bloodbath_needed(marked):
		bath_label = "%s (%s)" % [String(bloodbath.get("concentrated_label", "Concentrated Attack")), bath_label]
	if needed > 0 and _marker_total(marked) >= needed:
		options.append(RollChoice.Option.new(BLOODBATH, bath_label, 1, 0))
		label += ", or %d of them for a %s (+%d die kept)" % [needed, bath_label, int(bloodbath.get("kept_dice", 1))]
	var choice: RollChoice = RollChoice.new(id, player, marked.id, label, options)
	choice.bloodbath_cost = needed
	return choice


func spend_error(state: GameState, choice: RollChoice, amounts: Array[int]) -> String:
	var error: String = super(state, choice, amounts)
	if error != "":
		return error
	var marked: ModelState = state.get_model(choice.model_id)
	for i: int in choice.options.size():
		var kind: StringName = choice.options[i].key
		if kind == BLOODBATH:
			continue
		if marked == null or amounts[i] > marked.marker_count(kind):
			return "The model does not have %d %s markers." % [amounts[i], String(kind)]
	var bath: int = _bloodbath_index(choice)
	if bath != -1 and amounts[bath] > 0:
		var needed: int = choice.bloodbath_cost
		if _spent(choice, amounts) < needed:
			return "A Bloodbath takes %d markers; %d chosen." % [needed, _spent(choice, amounts)]
	return ""


func spend(state: GameState, _request: RollRequest, choice: RollChoice, amounts: Array[int]) -> Array[RollModifier]:
	var result: Array[RollModifier] = []
	var marked: ModelState = state.get_model(choice.model_id)
	var bath: int = _bloodbath_index(choice)
	# Markers that go to a Bloodbath rather than a die each, first kinds first.
	var to_bath: int = choice.bloodbath_cost if bath != -1 and amounts[bath] > 0 else 0
	if to_bath > 0:
		result.append(RollModifier.kept_dice(
			"%s: %d markers on model %d" % [choice.options[bath].label, to_bath, marked.id],
			int(bloodbath.get("kept_dice", 1)), BLOODBATH
		))
	for i: int in choice.options.size():
		var amount: int = amounts[i]
		var option: RollChoice.Option = choice.options[i]
		if amount <= 0 or option.key == BLOODBATH:
			continue
		marked.set_markers(option.key, marked.marker_count(option.key) - amount)
		var bathed: int = mini(amount, to_bath)
		to_bath -= bathed
		var for_dice: int = amount - bathed
		if for_dice <= 0:
			continue
		var noun: String = option.label.to_lower() + (" marker" if for_dice == 1 else " markers")
		var label: String = "%d %s on model %d" % [for_dice, noun, marked.id]
		result.append(RollModifier.new(label, option.dice_per_unit * for_dice, false, id))
	return result


## How many markers a Bloodbath on `request` against `marked` takes, or 0
## when none is possible on it.
func bloodbath_cost(request: RollRequest, marked: ModelState) -> int:
	if bloodbath.is_empty() or request.kind != RollRequest.Kind.INJURY:
		return 0
	if not request.context.has(StringName(String(bloodbath.get("context", "")))):
		return 0
	var needed: int = _bloodbath_needed(marked)
	var concentrated: int = int(bloodbath.get("concentrated", 0))
	if concentrated > 0 and request.context.get(StringName(String(bloodbath.get("concentrated_context", ""))), false):
		needed = mini(needed, concentrated)
	return needed


func _bloodbath_needed(marked: ModelState) -> int:
	return int(bloodbath.get("down" if marked.down else "standing", 0))


func _marker_total(marked: ModelState) -> int:
	var total: int = 0
	for kind: StringName in markers:
		total += marked.marker_count(kind)
	return total


func _bloodbath_index(choice: RollChoice) -> int:
	for i: int in choice.options.size():
		if choice.options[i].key == BLOODBATH:
			return i
	return -1


## The markers chosen in `amounts` (not counting the Bloodbath option).
func _spent(choice: RollChoice, amounts: Array[int]) -> int:
	var total: int = 0
	for i: int in choice.options.size():
		if choice.options[i].key != BLOODBATH:
			total += amounts[i]
	return total


func _marked(state: GameState, request: RollRequest) -> ModelState:
	match request.kind:
		RollRequest.Kind.SUCCESS:
			return state.get_model(request.actor_id)
		RollRequest.Kind.INJURY:
			return state.get_model(request.target_id)
	return null


func _dice_per_marker(request: RollRequest) -> int:
	match request.kind:
		RollRequest.Kind.SUCCESS:
			return success_dice
		RollRequest.Kind.INJURY:
			return injury_dice
	return 0
