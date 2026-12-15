class_name DiceTray
extends PanelContainer
## The dice tray: shows one roll from core's events, in order: what is being
## rolled and by whom, the modifier breakdown (cancelled plus and minus dice
## struck through), the pre-roll prompts, then the dice, which tumble briefly
## and land on the values core already rolled, the kept ones highlighted,
## then the total and the outcome. It never rolls or decides anything.
## A click or a key while the dice tumble skips to the result.
## Brief 026b: a few seconds after the result, or on a click, it shrinks to
## one line ("Injury roll: 7, goes Down"); a click on that line opens it
## again. Its Log button opens the last LOG_SIZE roll results and event lines.

## One count per option of the choice.
signal choice_answered(amounts: Array[int])

const TUMBLE_SECONDS: float = 0.9
const TUMBLE_STEP_SECONDS: float = 0.07
const LAND_SECONDS: float = 0.3
const OUTCOME_SECONDS: float = 0.35
## How long a finished roll stays open before it shrinks to one line.
const COLLAPSE_SECONDS: float = 4.0
const LOG_SIZE: int = 30

var _title: RichTextLabel
var _summary: Label
var _log_button: Button
var _body: VBoxContainer
var _log_scroll: ScrollContainer
var _log_label: RichTextLabel
var _log: PackedStringArray = PackedStringArray()
## Shrunk to one line; seconds until it shrinks (-1: not counting).
var _collapsed: bool = false
var _collapse_in: float = -1.0
var _logged_roll: bool = true
var _breakdown: RichTextLabel
var _prompt_box: VBoxContainer
var _prompt_label: RichTextLabel
var _prompt_buttons: HBoxContainer
var _dice_row: HFlowContainer
var _total: RichTextLabel
var _outcome: RichTextLabel
var _hint: Label

var _roll: ActiveRoll = null
var _choice_lines: PackedStringArray = PackedStringArray()
var _result: RollResult = null
var _faces: Array[DieFace] = []
var _elapsed: float = 0.0
var _animating: bool = false
var _on_done: Callable = Callable()
var _ended_activation: bool = false
## The counts picked so far in a prompt with several options.
var _picked: Array[int] = []
## What an injury roll did, in words (shown under the outcome); for a
## success roll, what its result led to (a charge failing).
var _effect: String = ""
## Why the next roll is made (a ledge roll), and why the current one is.
var _next_reason: String = ""
var _reason: String = ""


func _init() -> void:
	name = "DiceTray"
	custom_minimum_size = Vector2(380, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var titles: VBoxContainer = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	_title = BattleTheme.rich(18)
	titles.add_child(_title)
	_summary = Label.new()
	_summary.name = "Summary"
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_summary.clip_text = true
	_summary.custom_minimum_size = Vector2(200, 0)
	_summary.visible = false
	titles.add_child(_summary)
	_log_button = BattleTheme.button("Log", "LogButton", "SmallButton")
	_log_button.toggle_mode = true
	_log_button.tooltip_text = "The last %d rolls and events" % LOG_SIZE
	_log_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_log_button.toggled.connect(func(on: bool) -> void: show_log(on))
	head.add_child(_log_button)
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.add_theme_constant_override("separation", 8)
	box.add_child(_body)
	_breakdown = BattleTheme.rich(15)
	_body.add_child(_breakdown)
	_prompt_box = VBoxContainer.new()
	_prompt_box.name = "Prompt"
	_prompt_label = BattleTheme.rich(16)
	_prompt_box.add_child(_prompt_label)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.name = "PromptButtons"
	_prompt_box.add_child(_prompt_buttons)
	_body.add_child(_prompt_box)
	_dice_row = HFlowContainer.new()
	_dice_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_dice_row.add_theme_constant_override("h_separation", 10)
	_dice_row.add_theme_constant_override("v_separation", 8)
	_body.add_child(_dice_row)
	_total = BattleTheme.rich(17)
	_body.add_child(_total)
	_outcome = BattleTheme.rich(22)
	_body.add_child(_outcome)
	_hint = BattleTheme.label("Click or press a key to skip", 13, UiStyle.DIM_COLOUR)
	_hint.visible = false
	_body.add_child(_hint)
	_log_scroll = ScrollContainer.new()
	_log_scroll.name = "LogPanel"
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_scroll.custom_minimum_size = Vector2(0, 240)
	_log_scroll.visible = false
	box.add_child(_log_scroll)
	_log_label = BattleTheme.rich(14)
	_log_label.name = "LogText"
	_log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_scroll.add_child(_log_label)
	visible = false


## ROLL_REQUESTED: a new roll replaces whatever the tray showed.
func begin(roll: ActiveRoll) -> void:
	_finish_animation(false)
	_roll = roll
	_result = null
	_choice_lines.clear()
	_ended_activation = false
	_effect = ""
	_reason = _next_reason
	_next_reason = ""
	var request: RollRequest = roll.request
	var who: String = "both players" if request.roller < 0 else UiStyle.player_bb(request.roller)
	var model_text: String = "" if request.actor_id < 0 else ", model %d" % request.actor_id
	_title.text = "[b]%s[/b]  —  %s%s" % [request.label, who, model_text]
	_clear_prompt()
	_clear_dice()
	_total.text = ""
	_outcome.text = ""
	_hint.visible = false
	_show_breakdown(roll.modifiers)
	_logged_roll = false
	_expand()


## Why the next roll is made, shown with it (LEDGE_ROLL: a line saying why
## the ledge roll is rolled).
func set_reason(text: String) -> void:
	_next_reason = text


## ROLL_CHOICE_MADE: the answer goes into the breakdown.
func add_choice(event: GameEvent) -> void:
	_clear_prompt()
	var amount: int = event.data.get("amount", 0)
	if amount == 0:
		_choice_lines.append("[color=#%s]%s spends none[/color]" % [UiStyle.DIM_COLOUR.to_html(false), UiStyle.player_name(event.player)])
	if _roll != null:
		_show_breakdown(_roll.modifiers)


## DECISION_NEEDED for a pre-roll choice: buttons 0..maximum. With several
## options (blood and infection markers), one row of counts per option and a
## button to spend them.
func ask_choice(decision: PendingDecision) -> void:
	_clear_prompt()
	var choice: RollChoice = decision.choice
	_prompt_label.text = "%s: %s?" % [UiStyle.player_bb(decision.player), choice.label]
	if choice.options.size() <= 1:
		for amount: int in range(0, choice.maximum + 1):
			var text: String = "None" if amount == 0 else str(amount)
			var button: Button = BattleTheme.button(text, "Spend%d" % amount)
			button.custom_minimum_size = Vector2(52, 34)
			button.pressed.connect(func() -> void: choice_answered.emit([amount] as Array[int]))
			_prompt_buttons.add_child(button)
	else:
		_picked.clear()
		_picked.resize(choice.options.size())
		var rows: VBoxContainer = VBoxContainer.new()
		rows.name = "Rows"
		_prompt_buttons.add_child(rows)
		rows.add_theme_constant_override("separation", 6)
		for i: int in choice.options.size():
			var option: RollChoice.Option = choice.options[i]
			var row: HBoxContainer = HBoxContainer.new()
			row.name = "Row%d" % i
			row.add_theme_constant_override("separation", 4)
			# A fixed width and no wrapping: an autowrapping label in a row gets
			# no width and wraps one letter per line, stretching the whole row.
			var name_label: Label = BattleTheme.label("%s:" % option.label, 15)
			name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			name_label.custom_minimum_size = Vector2(90, 0)
			name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(name_label)
			var group: ButtonGroup = ButtonGroup.new()
			for amount: int in range(0, option.maximum + 1):
				var button: Button = BattleTheme.button(str(amount), "Pick%d_%d" % [i, amount])
				button.custom_minimum_size = Vector2(40, 32)
				button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				button.toggle_mode = true
				button.button_group = group
				button.button_pressed = amount == 0
				button.add_theme_color_override("font_pressed_color", UiStyle.GOLD_COLOUR)
				button.add_theme_stylebox_override("pressed", _picked_box())
				var index: int = i
				button.toggled.connect(func(on: bool) -> void:
					if on:
						_picked[index] = amount
				)
				row.add_child(button)
			rows.add_child(row)
		var spend: Button = BattleTheme.button("Spend these", "SpendPicked")
		spend.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		spend.pressed.connect(func() -> void: choice_answered.emit(_picked.duplicate()))
		rows.add_child(spend)
	_prompt_box.visible = true
	_expand()


## Presses the prompt's button for `amount` (as a click would).
func press_choice(amount: int) -> bool:
	var button: Button = _prompt_buttons.get_node_or_null("Spend%d" % amount)
	if button == null:
		return false
	button.pressed.emit()
	return true


## The look of the picked count in a row: a gold frame, no extra margins.
static func _picked_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.25, 0.2, 0.08)
	box.border_color = UiStyle.GOLD_COLOUR
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(4)
	return box


## A button of the prompt by node name (Spend<n>, Pick<option>_<n>,
## SpendPicked), or null. For scripted runs that click it for real.
func prompt_button(button_name: String) -> Button:
	return _prompt_buttons.find_child(button_name, true, false) as Button


## In a prompt with several options: picks `amounts` and presses Spend.
func press_choices(amounts: Array[int]) -> bool:
	var rows: Node = _prompt_buttons.get_node_or_null("Rows")
	if rows == null:
		return false
	for i: int in amounts.size():
		var button: Button = rows.find_child("Pick%d_%d" % [i, amounts[i]], true, false)
		if button == null:
			return false
		button.button_pressed = true
	(rows.get_node("SpendPicked") as Button).pressed.emit()
	return true


## Lines of text with no dice.
func show_notes(title: String, lines: PackedStringArray) -> void:
	_finish_animation(true)
	_roll = null
	_result = null
	_effect = ""
	_title.text = "[b]%s[/b]" % title
	_breakdown.text = "\n".join(lines)
	_clear_prompt()
	_clear_dice()
	_total.text = ""
	_outcome.text = ""
	_hint.visible = false
	_expand()
	_collapse_in = COLLAPSE_SECONDS
	add_log("[b]%s[/b]: %s" % [title, "; ".join(lines)])


## One more line under the notes shown (show_notes()).
func add_note(text: String) -> void:
	if _roll != null or _breakdown.text == "":
		return
	_breakdown.text += "\n" + text
	add_log(text)


## The tray's text, for scripted checks.
func text() -> String:
	return "%s | %s | %s | %s" % [_title.get_parsed_text(), _breakdown.get_parsed_text(), _total.get_parsed_text(), _outcome.get_parsed_text()]


## INJURY_APPLIED: what the injury roll did, in words (and the charge
## distance after the charge D6).
func show_effect(text: String) -> void:
	_effect = text
	if not _animating and _result != null:
		_show_outcome()


## Adds to what the roll did (a keyword's extra blood marker after the
## injury result: "Fire: one more blood marker").
func add_effect(text: String) -> void:
	show_effect(text if _effect == "" else "%s; %s" % [_effect, text])


## A modifier's name for the total line: what comes before a colon
## ("Armour Piercing: Armour 2 → 1"), else its first word ("Armour 2").
static func _short_label(label: String) -> String:
	if label.contains(":"):
		return label.get_slice(":", 0)
	return label.get_slice(" ", 0)


## ROLL_RESOLVED: tumbles, lands on the rolled values, then shows the outcome
## and calls `on_done`.
func show_result(result: RollResult, on_done: Callable) -> void:
	_clear_prompt()
	_result = result
	_on_done = on_done
	_show_breakdown(result.modifiers)
	_clear_dice()
	var roll_off: bool = result.request.kind == RollRequest.Kind.ROLL_OFF
	for i: int in result.dice.size():
		var holder: VBoxContainer = VBoxContainer.new()
		var face: DieFace = DieFace.new()
		holder.add_child(face)
		if roll_off:
			var caption: Label = BattleTheme.label(UiStyle.player_name(i).split(" (")[0], 13, UiStyle.player_colour(i))
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			holder.add_child(caption)
		_dice_row.add_child(holder)
		_faces.append(face)
	_total.text = ""
	_outcome.text = ""
	_hint.visible = true
	_elapsed = 0.0
	_animating = true
	_expand()
	_update_faces()


## ACTIVATION_ENDED right after this roll, because it was a failed risky roll.
func note_activation_ended() -> void:
	_ended_activation = true
	if not _animating and _result != null:
		_show_outcome()


func is_animating() -> bool:
	return _animating


func skip() -> void:
	if _animating:
		_finish_animation(true)


## The roll shown is over: the tray shrinks to its one line (it stays up,
## for the Log, once there is anything to look back at).
func close() -> void:
	_finish_animation(true)
	_collapse()


## Whether the tray is shrunk to one line.
func is_collapsed() -> bool:
	return _collapsed


## Opens or closes the log of the last rolls and event lines.
func show_log(on: bool) -> void:
	_log_button.set_pressed_no_signal(on)
	_log_scroll.visible = on
	if on:
		_log_label.text = "\n".join(_log)
		_scroll_log_down.call_deferred()
	visible = visible or on


func is_log_open() -> bool:
	return _log_scroll.visible


## A line for the log (an event line or a roll's result; BBCode).
func add_log(text: String) -> void:
	if text == "":
		return
	_log.append(text)
	while _log.size() > LOG_SIZE:
		_log.remove_at(0)
	if _log_scroll.visible:
		_log_label.text = "\n".join(_log)
		_scroll_log_down.call_deferred()
	if not visible and not _animating:
		_collapse()


## The log's lines, oldest first (for scripted checks).
func log_lines() -> PackedStringArray:
	return _log


func _scroll_log_down() -> void:
	_log_scroll.scroll_vertical = int(_log_label.get_combined_minimum_size().y)


func _expand() -> void:
	_collapsed = false
	_collapse_in = -1.0
	_title.visible = true
	_summary.visible = false
	_body.visible = true
	visible = true


func _collapse() -> void:
	if _prompt_box.visible:
		return
	_collapse_in = -1.0
	_collapsed = true
	_summary.text = summary()
	_title.visible = false
	_summary.visible = true
	_body.visible = false
	visible = _summary.text != "" or not _log.is_empty()
	if _summary.text == "":
		_summary.text = "Rolls and events"


## The one line the tray shrinks to: the roll and its result.
func summary() -> String:
	if _result == null:
		return _title.get_parsed_text()
	if _result.request.kind == RollRequest.Kind.ROLL_OFF:
		return "%s: %s, %s" % [_result.request.label, _total.get_parsed_text(), _outcome.get_parsed_text()]
	return "%s: %d, %s" % [_result.request.label, _result.total, _outcome.get_parsed_text()]


func _process(delta: float) -> void:
	if _collapse_in > 0.0:
		_collapse_in -= delta
		if _collapse_in <= 0.0:
			_collapse()
	if not _animating:
		return
	_elapsed += delta
	_update_faces()
	if _elapsed >= TUMBLE_SECONDS + LAND_SECONDS + OUTCOME_SECONDS:
		_finish_animation(true)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		return
	if (event as InputEventMouseButton).button_index != MOUSE_BUTTON_LEFT:
		return
	if _animating:
		skip()
	elif _collapsed and (_result != null or _breakdown.text != ""):
		_expand()
		_collapse_in = COLLAPSE_SECONDS
	else:
		_collapse()
	accept_event()


func _update_faces() -> void:
	if _result == null:
		return
	var step: int = int(_elapsed / TUMBLE_STEP_SECONDS)
	for i: int in _faces.size():
		var final_value: int = _result.dice[i]
		if _elapsed < TUMBLE_SECONDS:
			# A display-only cycle through the faces; the result is already fixed.
			var shown: int = (final_value + step * (i + 2) + i) % 6 + 1
			_faces[i].show_value(shown, DieFace.Look.TUMBLING, sin(step * 1.7 + i) * 0.35)
		elif _elapsed < TUMBLE_SECONDS + LAND_SECONDS:
			_faces[i].show_value(final_value, DieFace.Look.PLAIN)
		else:
			var look: DieFace.Look = DieFace.Look.KEPT if _result.kept[i] else DieFace.Look.DROPPED
			if _result.request.kind == RollRequest.Kind.ROLL_OFF:
				look = DieFace.Look.KEPT if _result.winner == i else DieFace.Look.DROPPED
			_faces[i].show_value(final_value, look)
	if _elapsed >= TUMBLE_SECONDS + LAND_SECONDS:
		_show_outcome()


func _finish_animation(call_done: bool) -> void:
	if not _animating:
		return
	_animating = false
	_elapsed = TUMBLE_SECONDS + LAND_SECONDS + OUTCOME_SECONDS
	_update_faces()
	_show_outcome()
	_hint.visible = false
	_collapse_in = COLLAPSE_SECONDS
	var done: Callable = _on_done
	_on_done = Callable()
	if call_done and done.is_valid():
		done.call()


func _show_outcome() -> void:
	if _result == null:
		return
	var request: RollRequest = _result.request
	if request.kind == RollRequest.Kind.ROLL_OFF:
		_total.text = "%d against %d" % [_result.dice[0], _result.dice[1]]
		if _result.winner == -1:
			_outcome.text = "[color=#%s]Draw: roll again[/color]" % UiStyle.GOLD_COLOUR.to_html(false)
		else:
			_outcome.text = "%s wins" % UiStyle.player_bb(_result.winner)
		_log_roll()
		return
	var kept: PackedStringArray = PackedStringArray()
	for value: int in _result.kept_dice():
		kept.append(str(value))
	var sum: String = " + ".join(kept)
	if request.kind == RollRequest.Kind.D3:
		sum = "%s halved, rounding up" % sum
	for modifier: RollModifier in _result.modifiers:
		if modifier.total != 0:
			sum += " %s %d %s" % ["+" if modifier.total > 0 else "−", absi(modifier.total), _short_label(modifier.label)]
	_total.text = "Total %d  [color=#%s](%s)[/color]" % [_result.total, UiStyle.DIM_COLOUR.to_html(false), sum]
	var text: String = ""
	match _result.outcome:
		RollResult.Outcome.CRITICAL:
			text = "[color=#%s]Critical![/color]" % UiStyle.GOLD_COLOUR.to_html(false)
		RollResult.Outcome.SUCCESS:
			text = "[color=#%s]Success[/color]" % UiStyle.GOOD_COLOUR.to_html(false)
		RollResult.Outcome.FAILURE:
			text = "[color=#%s]Failure[/color]" % UiStyle.BAD_COLOUR.to_html(false)
	if (request.kind == RollRequest.Kind.INJURY or request.kind == RollRequest.Kind.D6 or request.kind == RollRequest.Kind.D3) and _effect != "":
		text = "[color=#%s]%s[/color]" % [UiStyle.GOLD_COLOUR.to_html(false), _effect]
	elif _effect != "":
		text += "  [color=#%s]— %s[/color]" % [UiStyle.BAD_COLOUR.to_html(false), _effect]
	if _ended_activation:
		text += "  [color=#%s]— activation ends[/color]" % UiStyle.BAD_COLOUR.to_html(false)
	_outcome.text = text
	_log_roll()


## The roll's result goes into the log once, when its outcome is first shown.
func _log_roll() -> void:
	if _logged_roll or _animating:
		return
	_logged_roll = true
	add_log("[b]%s[/b]" % summary())


## The base roll and every modifier line, with cancelled plus and minus dice
## (the first ones of each sign, in list order) struck through.
func _show_breakdown(modifiers: Array[RollModifier]) -> void:
	if _roll == null:
		return
	var request: RollRequest = _roll.request
	var kept_count: int = RollResolver.dice_kept(request, modifiers)
	var lines: PackedStringArray = PackedStringArray()
	if _reason != "":
		lines.append("[color=#%s]%s[/color]" % [UiStyle.GOLD_COLOUR.to_html(false), _reason])
	match request.kind:
		RollRequest.Kind.ROLL_OFF:
			lines.append("One d6 each, the higher wins")
		RollRequest.Kind.D3:
			lines.append("D3: one d6, halved rounding up")
		RollRequest.Kind.SUCCESS:
			lines.append("%dd6, %d+ succeeds%s" % [
				kept_count, RollRequest.SUCCESS_TARGET, ", 12+ is a critical" if request.allows_critical else ""
			])
		_:
			lines.append("%dd6" % kept_count)
	if request.risky:
		lines.append("[color=#%s]Risky[/color]: a failure ends the activation" % UiStyle.BAD_COLOUR.to_html(false))
	var plus: int = 0
	var minus: int = 0
	for modifier: RollModifier in modifiers:
		if modifier.dice > 0:
			plus += modifier.dice
		else:
			minus -= modifier.dice
	var cancel_plus: int = mini(plus, minus)
	var cancel_minus: int = cancel_plus
	for modifier: RollModifier in modifiers:
		var tokens: PackedStringArray = PackedStringArray()
		for k: int in absi(modifier.dice):
			if modifier.dice > 0:
				tokens.append(_token("+1", cancel_plus > 0, UiStyle.GOOD_COLOUR))
				cancel_plus -= 1
			else:
				tokens.append(_token("−1", cancel_minus > 0, UiStyle.BAD_COLOUR))
				cancel_minus -= 1
		if modifier.makes_risky:
			tokens.append("[color=#%s]risky[/color]" % UiStyle.BAD_COLOUR.to_html(false))
		if modifier.kept != 0:
			tokens.append("[b][color=#%s]%+d die kept[/color][/b]" % [UiStyle.GOLD_COLOUR.to_html(false), modifier.kept])
		if modifier.total != 0:
			tokens.append("[b][color=#%s]%s%d to the total[/color][/b]" % [
				(UiStyle.GOOD_COLOUR if modifier.total > 0 else UiStyle.BAD_COLOUR).to_html(false),
				"+" if modifier.total > 0 else "−", absi(modifier.total)
			])
		lines.append("• %s   %s" % [modifier.label, " ".join(tokens)])
	lines.append_array(_choice_lines)
	var net: int = plus - minus
	if plus > 0 and minus > 0:
		lines.append("[color=#%s]%d plus and %d minus cancel: %s[/color]" % [
			UiStyle.DIM_COLOUR.to_html(false), mini(plus, minus), mini(plus, minus), _net_text(net, kept_count)
		])
	elif net != 0:
		lines.append("[color=#%s]%s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), _net_text(net, kept_count)])
	_breakdown.text = "\n".join(lines)


func _net_text(net: int, kept: int) -> String:
	if net == 0:
		return "no extra dice"
	return "roll %d, keep the %s %d" % [kept + absi(net), "highest" if net > 0 else "lowest", kept]


func _token(text: String, cancelled: bool, colour: Color) -> String:
	if cancelled:
		return "[s][color=#%s]%s[/color][/s]" % [UiStyle.DIM_COLOUR.to_html(false), text]
	return "[b][color=#%s]%s[/color][/b]" % [colour.to_html(false), text]


func _clear_prompt() -> void:
	_prompt_label.text = ""
	for child: Node in _prompt_buttons.get_children():
		child.queue_free()
		_prompt_buttons.remove_child(child)
	_prompt_box.visible = false


func _clear_dice() -> void:
	for child: Node in _dice_row.get_children():
		_dice_row.remove_child(child)
		child.queue_free()
	_faces.clear()


## Online (brief 015): the opponent decides on this roll; a waiting line
## where their prompt would be.
func show_waiting(text: String) -> void:
	_clear_prompt()
	_prompt_label.text = text
	_prompt_box.visible = true
	_expand()
