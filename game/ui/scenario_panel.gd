class_name ScenarioPanel
extends PanelContainer
## Rolling a random scenario (brief 026, ruling 3): while the match is in its
## SCENARIO phase, a row per part (deployment, battlefield, victory
## condition, the four glorious deeds) with a dropdown to pick it by hand
## and a Roll button, Roll everything, the briefing so far, and a Confirm
## per player. Victory conditions not built yet are greyed out. Player 1
## (online: the host) rolls and picks; the other player sees the result and
## confirms. Reads core state and reports presses as signals.

signal part_rolled(part: String)
signal part_picked(part: String, value: String)
signal confirmed(player: int)

## Online: the player this screen belongs to (-1: hot seat).
var local_player: int = -1

var _rows: VBoxContainer
var _briefing: RichTextLabel
var _confirm_box: HBoxContainer
var _key: String = ""


func _init() -> void:
	name = "ScenarioPanel"
	add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.3)))
	custom_minimum_size = Vector2(760, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title: RichTextLabel = UiStyle.rich(20)
	title.text = "[center][b]Random scenario[/b][/center]"
	box.add_child(title)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	box.add_child(_rows)
	_briefing = UiStyle.rich(15)
	_briefing.name = "ScenarioBriefing"
	box.add_child(_briefing)
	_confirm_box = HBoxContainer.new()
	_confirm_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm_box.add_theme_constant_override("separation", 12)
	box.add_child(_confirm_box)


func refresh(state: GameState) -> void:
	var m: MatchState = state.match_state
	visible = m != null and m.phase == MatchState.Phase.SCENARIO
	if not visible:
		_key = ""
		return
	var key: String = "%s/%s/%s/%s/%s" % [str(m.parts), str(m.part_notes), str(m.confirmed), state.active_roll != null, local_player]
	if key == _key:
		return
	_key = key
	var data: RandomParts = RandomParts.standard()
	var setter: bool = local_player < 0 or local_player == RandomSetup.SETTER
	var busy: bool = state.active_roll != null
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_row(RandomParts.DEPLOYMENT, "Deployment", data.deployments, String(m.parts[RandomParts.DEPLOYMENT]), {}, setter and not busy, true)
	_row(RandomParts.BATTLEFIELD, "Battlefield", data.battlefields, String(m.parts[RandomParts.BATTLEFIELD]), {}, setter and not busy, true)
	var greyed: Dictionary = {}
	for v: Dictionary in data.victories:
		if not bool(v.get("built", false)):
			greyed[String(v["id"])] = "brief 027"
		var ban: String = data.ban_reason(String(m.parts[RandomParts.DEPLOYMENT]), String(v["id"]))
		if ban != "":
			greyed[String(v["id"])] = "not with this deployment"
	_row(RandomParts.VICTORY, "Victory condition", data.victories, String(m.parts[RandomParts.VICTORY]), greyed, setter and not busy, true)
	var deeds: Array = m.parts[RandomParts.DEEDS]
	for i: int in RandomParts.DEED_SLOTS:
		var group: String = RandomParts.SLOT_GROUPS[i]
		var list: Array[Dictionary] = []
		for id: String in data.deed_groups.get(group, PackedStringArray()):
			list.append({"id": id, "name": data.name_of(RandomParts.DEEDS, id)})
		_row("deed%d" % i, "Deed %d (group %s)" % [i + 1, group], list, String(deeds[i]), {}, setter and not busy, i == 0)
	var all: Button = UiStyle.button("Roll everything", "RollAll")
	all.disabled = not setter or busy
	all.pressed.connect(func() -> void: part_rolled.emit(RandomSetup.ALL))
	_rows.add_child(all)
	_briefing.text = _briefing_text(m)
	for child: Node in _confirm_box.get_children():
		_confirm_box.remove_child(child)
		child.queue_free()
	var error: String = data.parts_error(m.parts)
	for player: int in 2:
		if local_player >= 0 and player != local_player:
			var other: Label = UiStyle.label("%s: %s" % [UiStyle.player_name(player), "confirmed" if m.confirmed[player] else "not yet"], 15)
			_confirm_box.add_child(other)
			continue
		var button: Button = UiStyle.button("%s: confirmed" % UiStyle.player_name(player) if m.confirmed[player] else "Confirm (%s)" % UiStyle.player_name(player), "ConfirmScenario%d" % player)
		button.add_theme_color_override("font_color", UiStyle.player_colour(player))
		button.custom_minimum_size = Vector2(240, 38)
		button.disabled = m.confirmed[player] or error != "" or busy
		button.tooltip_text = error
		button.pressed.connect(func() -> void: confirmed.emit(player))
		_confirm_box.add_child(button)


func _row(part: String, heading: String, list: Array[Dictionary], current: String, greyed: Dictionary, enabled: bool, roll_button: bool) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_label: Label = UiStyle.label(heading, 15)
	name_label.custom_minimum_size = Vector2(170, 0)
	row.add_child(name_label)
	var pick: OptionButton = OptionButton.new()
	pick.name = "Pick_%s" % part
	pick.custom_minimum_size = Vector2(360, 0)
	pick.add_item("—")
	pick.set_item_metadata(0, "")
	var selected: int = 0
	for each: Dictionary in list:
		var id: String = String(each.get("id", ""))
		var text: String = String(each.get("name", id))
		if greyed.has(id):
			text += " (%s)" % greyed[id]
		pick.add_item(text)
		var index: int = pick.item_count - 1
		pick.set_item_metadata(index, id)
		pick.set_item_disabled(index, greyed.has(id))
		if id == current:
			selected = index
	pick.select(selected)
	pick.disabled = not enabled
	pick.item_selected.connect(func(index: int) -> void:
		var value: String = String(pick.get_item_metadata(index))
		if value != "":
			part_picked.emit(part, value)
	)
	row.add_child(pick)
	if roll_button:
		var roll_part: String = RandomParts.DEEDS if part.begins_with("deed") else part
		var roll: Button = UiStyle.button("Roll" if roll_part != RandomParts.DEEDS else "Roll deeds", "Roll_%s" % roll_part)
		roll.disabled = not enabled
		roll.pressed.connect(func() -> void: part_rolled.emit(roll_part))
		row.add_child(roll)
	_rows.add_child(row)


static func _briefing_text(m: MatchState) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for line: String in RandomScenario.briefing(m.parts):
		lines.append(line)
	for part: Variant in m.part_notes:
		lines.append("[color=#%s]%s[/color]" % [UiStyle.GOLD_COLOUR.to_html(false), String(m.part_notes[part])])
	var registry: VpRegistry = VpRegistry.standard()
	for id: Variant in m.parts[RandomParts.DEEDS]:
		if String(id) != "":
			var deed: VpSource = registry.create(StringName(String(id)))
			lines.append("Deed — %s: %s" % [deed.label, deed.meaning])
	if lines.is_empty():
		return "Roll or pick each part."
	return "\n".join(lines).replace("\"", "″")


## The briefing's text (for scripted checks).
func text() -> String:
	return _briefing.get_parsed_text()
