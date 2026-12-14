class_name GroupsPanel
extends PanelContainer
## Splitting the warband (brief 026, ruling 4): while core waits for
## SPLIT_WARBAND, the deciding player's models, each with a box for the
## second group (reinforcements; Chance Encounter: the turn-2 group), the
## rule, and Confirm, disabled with the reason until the deployment's rule
## is met (ReserveRule.group_error()). Reports the groups as a signal.

signal groups_confirmed(player: int, second: Array[int])

## Online: the player this screen belongs to (-1: hot seat).
var local_player: int = -1

var _title: RichTextLabel
var _list: VBoxContainer
var _reason: RichTextLabel
var _confirm: Button
var _player: int = -1
var _second: Array[int] = []
var _key: String = ""


func _init() -> void:
	name = "GroupsPanel"
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.3)))
	custom_minimum_size = Vector2(560, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_title = UiStyle.rich(17)
	box.add_child(_title)
	_list = VBoxContainer.new()
	box.add_child(_list)
	_reason = UiStyle.rich(14)
	box.add_child(_reason)
	_confirm = UiStyle.button("Confirm groups", "ConfirmGroups")
	_confirm.pressed.connect(func() -> void: groups_confirmed.emit(_player, _second.duplicate()))
	box.add_child(_confirm)


## The player who sets their groups on this screen now, or -1.
static func deciding_player(state: GameState, p_local_player: int) -> int:
	var pending: PendingDecision = state.pending
	if pending == null or pending.kind != PendingDecision.Kind.SPLIT_WARBAND:
		return -1
	var m: MatchState = state.match_state
	for player: int in 2:
		if m.groups_set[player] or not pending.is_for(player):
			continue
		if p_local_player < 0 or p_local_player == player:
			return player
	return -1


func refresh(state: GameState) -> void:
	var player: int = deciding_player(state, local_player)
	visible = player >= 0
	if not visible:
		_key = ""
		return
	var split: ReserveRule = Reserves.of(state)
	var m: MatchState = state.match_state
	if player != _player:
		_player = player
		_second.clear()
	var key: String = "%d/%s" % [player, str(_second)]
	if key == _key:
		return
	_key = key
	var names: PackedStringArray = split.group_names()
	_title.text = "[b]%s: split your warband[/b]\n%s" % [UiStyle.player_bb(player), split.group_hint()]
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for entry: int in m.warbands[player].size():
		var box: CheckBox = CheckBox.new()
		box.name = "Group_%d" % entry
		box.text = "%s — %s" % [m.warbands[player].entry_text(entry, state.rules.units, state.rules.items), names[1] if _second.has(entry) else names[0]]
		box.button_pressed = _second.has(entry)
		box.toggled.connect(func(on: bool) -> void:
			if on and not _second.has(entry):
				_second.append(entry)
			elif not on:
				_second.erase(entry)
			_second.sort()
			refresh(state)
		)
		_list.add_child(box)
	var error: String = split.group_error(state, player, _second)
	_reason.text = "[color=#%s]%s[/color]" % [UiStyle.BAD_COLOUR.to_html(false), error] if error != "" else "Tick the models of the %s group." % names[1].to_lower()
	_confirm.disabled = error != ""
	_confirm.tooltip_text = error
