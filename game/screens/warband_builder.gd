class_name WarbandBuilder
extends Control
## Brief 022: the warband builder, opened from the start screen (Warbands).
## A list of the saved warbands (New, Edit, Copy, Delete, Back), a New page
## (faction, name, budget) and the editor: the faction's roster on the left
## (Add), the warband's models in the middle (name, items, cost, Copy,
## Remove), the picked model on the right (its figure when there is one, its
## items, and the armoury with what it may still take), totals at the top and
## everything still wrong at the bottom. WarbandCheck (core) decides all of
## it, the same check a match uses. Changes are kept only on Save.
##
## Saved to data/private/warbands/ when running from the editor, to
## user://warbands/ in an exported game. Files elsewhere (the public
## examples) can be copied but not edited or deleted here.

const START_SCENE: String = "res://game/screens/start_screen.tscn"

var rules: Ruleset = Ruleset.standard()
var library: FigureLibrary = FigureLibrary.standard()

## The list page: every warband file, read leniently (null: unreadable).
var paths: PackedStringArray = PackedStringArray()
var listed: Array[Warband] = []
var list_pick: int = -1

## The editor: the warband being edited, its check, the picked model (-1 none),
## and its file data when last saved ("" never saved: always unsaved).
var warband: Warband = null
var check: WarbandCheck = null
var picked: int = -1
var _saved_text: String = ""

var _list_page: PanelContainer
var _new_page: PanelContainer
var _edit_page: MarginContainer
var _rows: VBoxContainer
var _list_status: RichTextLabel
var _list_buttons: Dictionary[String, Button] = {}
var _faction_pick: OptionButton
var _faction_paths: PackedStringArray = PackedStringArray()
var _new_name: LineEdit
var _new_ducats: SpinBox
var _new_glory: SpinBox
var _new_status: RichTextLabel
var _name_edit: LineEdit
var _ducats_edit: SpinBox
var _glory_edit: SpinBox
var _totals: RichTextLabel
var _roster_box: VBoxContainer
var _models_box: VBoxContainer
var _detail_box: VBoxContainer
var _problems: RichTextLabel
var _edit_status: RichTextLabel
var _confirm: ConfirmationDialog
var _on_confirm: Callable
## The figure of the picked model (brief 020), when its unit has one.
var _figure_frame: SubViewportContainer
var _figure_viewport: SubViewport
var _figure: FigureView = null
var _figure_key: String = ""
var _rim: StandardMaterial3D
## Set while the editor's fields are filled, so their signals change nothing.
var _filling: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.1, 0.09, 0.08)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_confirm = ConfirmationDialog.new()
	_confirm.name = "ConfirmDialog"
	_confirm.confirmed.connect(func() -> void: _on_confirm.call())
	add_child(_confirm)
	_build_list_page()
	_build_new_page()
	_build_edit_page()
	show_list()


func _process(_delta: float) -> void:
	for panel: PanelContainer in [_list_page, _new_page]:
		panel.size = Vector2.ZERO
		panel.position = (size - panel.get_combined_minimum_size()) / 2.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _edit_page.visible:
			leave_editor()
		elif _new_page.visible:
			show_list()
		else:
			back_to_start()
		get_viewport().set_input_as_handled()


## Where the builder saves: the private data folder when running from the
## editor, user:// in an exported game (ruling 3).
static func save_folder() -> String:
	return Warband.PRIVATE_FOLDER if OS.has_feature("editor") else Warband.USER_FOLDER


static func can_write(path: String) -> bool:
	return path != "" and path.begins_with(save_folder())


func _ask(text: String, ok_text: String, on_ok: Callable) -> void:
	_confirm.dialog_text = text
	_confirm.ok_button_text = ok_text
	_on_confirm = on_ok
	_confirm.popup_centered()


# --- The list -------------------------------------------------------------------


func _build_list_page() -> void:
	_list_page = _page("ListPage", "Warbands")
	var box: VBoxContainer = _list_page.get_child(0)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(900, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_rows)
	_list_status = UiStyle.rich(15)
	_list_status.custom_minimum_size = Vector2(900, 0)
	box.add_child(_list_status)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	for entry: Array in [["Back", "BackButton", back_to_start], ["New", "NewButton", show_new], ["Edit", "EditButton", edit_picked],
			["Copy", "CopyButton", copy_picked], ["Delete", "DeleteButton", delete_picked]]:
		var button: Button = UiStyle.button(entry[0], entry[1])
		button.custom_minimum_size = Vector2(130, 42)
		button.pressed.connect(entry[2])
		row.add_child(button)
		_list_buttons[entry[0]] = button


## A centred panel with a title; its first child is the box to fill.
func _page(node_name: String, title: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = node_name
	panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.4)))
	add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UiStyle.label(title, 28, UiStyle.GOLD_COLOUR))
	return panel


func show_list() -> void:
	paths = Warband.files()
	listed.clear()
	for path: String in paths:
		var errors: PackedStringArray = PackedStringArray()
		listed.append(Warband.load_file(path, rules.units, rules.items, errors, false))
	list_pick = clampi(list_pick, -1, paths.size() - 1)
	_show_page(_list_page)
	_fill_list()


func _fill_list() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for i: int in paths.size():
		var button: Button = UiStyle.button(_list_text(i), "Warband%d" % i)
		button.toggle_mode = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_pressed_no_signal(i == list_pick)
		if listed[i] != null and not listed[i].problems.is_empty():
			button.tooltip_text = "\n".join(listed[i].problems)
		var index: int = i
		button.pressed.connect(func() -> void:
			list_pick = index
			_fill_list()
		)
		_rows.add_child(button)
	var chosen: Warband = listed[list_pick] if list_pick >= 0 else null
	var editable: bool = chosen != null and chosen.faction != null and can_write(chosen.path)
	_list_buttons["Edit"].disabled = not editable
	_list_buttons["Copy"].disabled = chosen == null or chosen.faction == null
	_list_buttons["Delete"].disabled = list_pick < 0 or not can_write(paths[list_pick])
	var note: String = "Saved in %s." % ProjectSettings.globalize_path(save_folder())
	if chosen != null and chosen.faction == null:
		note = "%s has no faction (an invented example): it can be picked for a match but not built on." % chosen.name
	elif chosen != null and not editable:
		note = "%s is not in %s: copy it to change it." % [chosen.name, save_folder()]
	elif list_pick >= 0 and chosen == null:
		note = Session.bad("%s cannot be read as a warband." % paths[list_pick].get_file())
	_list_status.text = note


func _list_text(index: int) -> String:
	var path: String = paths[index]
	var each: Warband = listed[index]
	if each == null:
		return "%s — cannot be read" % path.get_file()
	var parts: PackedStringArray = PackedStringArray([each.name])
	parts.append(each.faction.name if each.faction != null else "no faction")
	parts.append("%d model%s" % [each.size(), "" if each.size() == 1 else "s"])
	if each.faction != null:
		var result: WarbandCheck = WarbandCheck.run(each, rules.units, rules.items)
		parts.append(_cost_text(result))
	parts.append("legal" if each.problems.is_empty() else "NOT LEGAL")
	if not path.begins_with(Warband.PRIVATE_FOLDER) and not path.begins_with(Warband.USER_FOLDER):
		parts.append("example")
	return " — ".join(parts)


static func _cost_text(result: WarbandCheck) -> String:
	var text: String = "%d/%d ducats" % [result.ducats, result.budget_ducats]
	if result.glory > 0 or result.budget_glory > 0:
		text += ", %d/%d glory" % [result.glory, result.budget_glory]
	return text


func edit_picked() -> void:
	if list_pick < 0 or listed[list_pick] == null:
		return
	open_editor(listed[list_pick], true)


func copy_picked() -> void:
	if list_pick < 0 or listed[list_pick] == null or listed[list_pick].faction == null:
		return
	var errors: PackedStringArray = PackedStringArray()
	var copy: Warband = Warband.parse(&"copy", listed[list_pick].to_data(), rules.units, rules.items, "copy", errors, false)
	if copy == null:
		_list_status.text = Session.bad("; ".join(errors))
		return
	copy.name = "%s (copy)" % copy.name
	var error: String = copy.save(_new_path(copy.name))
	_list_status.text = Session.bad(error) if error != "" else "Copied to %s." % copy.path.get_file()
	if error == "":
		show_list()
		list_pick = paths.find(copy.path)
		_fill_list()


func delete_picked() -> void:
	if list_pick < 0 or not can_write(paths[list_pick]):
		return
	var path: String = paths[list_pick]
	var shown: String = listed[list_pick].name if listed[list_pick] != null else path.get_file()
	_ask("Delete %s? The file %s is removed for good." % [shown, path.get_file()], "Delete", func() -> void:
		var error: Error = DirAccess.remove_absolute(path)
		list_pick = -1
		show_list()
		if error != OK:
			_list_status.text = Session.bad("Could not delete %s (%s)." % [path.get_file(), error_string(error)])
	)


## A file in the save folder for a warband called `title` that is not taken.
static func _new_path(title: String) -> String:
	var base: String = ""
	for character: String in title.to_lower():
		base += character if (character >= "a" and character <= "z") or (character >= "0" and character <= "9") else "_"
	while base.contains("__"):
		base = base.replace("__", "_")
	base = base.strip_edges().trim_prefix("_").trim_suffix("_")
	if base == "":
		base = "warband"
	var path: String = save_folder().path_join(base + ".json")
	var n: int = 2
	while FileAccess.file_exists(path):
		path = save_folder().path_join("%s_%d.json" % [base, n])
		n += 1
	return path


func back_to_start() -> void:
	_swap_to(load(START_SCENE).instantiate())


func _swap_to(scene: Node) -> void:
	var tree: SceneTree = get_tree()
	tree.root.add_child(scene)
	tree.current_scene = scene
	queue_free()


func _show_page(page: Control) -> void:
	for each: Control in [_list_page, _new_page, _edit_page]:
		each.visible = each == page


# --- New --------------------------------------------------------------------------


func _build_new_page() -> void:
	_new_page = _page("NewPage", "New warband")
	var box: VBoxContainer = _new_page.get_child(0)
	_faction_pick = OptionButton.new()
	_faction_pick.name = "FactionPick"
	_row(box, "Faction:", _faction_pick)
	_new_name = LineEdit.new()
	_new_name.name = "NewNameEdit"
	_new_name.custom_minimum_size = Vector2(320, 34)
	_row(box, "Name:", _new_name)
	_new_ducats = _number("NewDucatsEdit", WarbandCheck.DEFAULT_DUCATS)
	_row(box, "Ducats:", _new_ducats)
	_new_glory = _number("NewGloryEdit", WarbandCheck.DEFAULT_GLORY)
	_row(box, "Glory:", _new_glory)
	_new_status = UiStyle.rich(15)
	_new_status.custom_minimum_size = Vector2(520, 0)
	box.add_child(_new_status)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var cancel: Button = UiStyle.button("Cancel", "CancelNewButton")
	cancel.custom_minimum_size = Vector2(130, 42)
	cancel.pressed.connect(show_list)
	row.add_child(cancel)
	var create: Button = UiStyle.button("Create", "CreateButton")
	create.custom_minimum_size = Vector2(130, 42)
	create.pressed.connect(create_new)
	row.add_child(create)


func _row(box: Container, text: String, field: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var label: Label = UiStyle.label(text, 16)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = Vector2(80, 0)
	row.add_child(label)
	row.add_child(field)


func _number(node_name: String, value: int) -> SpinBox:
	var spin: SpinBox = SpinBox.new()
	spin.name = node_name
	spin.min_value = 0
	spin.max_value = 100000
	spin.step = 1
	spin.rounded = true
	spin.value = value
	spin.custom_minimum_size = Vector2(120, 34)
	return spin


func show_new() -> void:
	_faction_pick.clear()
	_faction_paths.clear()
	for path: String in Faction.files():
		var errors: PackedStringArray = PackedStringArray()
		var faction: Faction = Faction.find(StringName(path.get_file().get_basename()), errors)
		if faction != null:
			_faction_paths.append(path)
			_faction_pick.add_item(faction.name)
	_new_name.text = ""
	_new_ducats.value = WarbandCheck.DEFAULT_DUCATS
	_new_glory.value = WarbandCheck.DEFAULT_GLORY
	_new_status.text = "" if not _faction_paths.is_empty() else Session.bad("No faction files found (%s)." % Faction.PRIVATE_FOLDER)
	_show_page(_new_page)


func create_new() -> void:
	if _faction_paths.is_empty():
		return
	if _new_name.text.strip_edges() == "":
		_new_status.text = Session.bad("Give it a name.")
		return
	var errors: PackedStringArray = PackedStringArray()
	var made: Warband = Warband.new()
	made.name = _new_name.text.strip_edges()
	made.faction = Faction.find(StringName(_faction_paths[_faction_pick.selected].get_file().get_basename()), errors)
	made.budget_ducats = int(_new_ducats.value)
	made.budget_glory = int(_new_glory.value)
	if made.faction == null:
		_new_status.text = Session.bad("; ".join(errors))
		return
	open_editor(made, false)


# --- The editor ---------------------------------------------------------------


func _build_edit_page() -> void:
	_edit_page = MarginContainer.new()
	_edit_page.name = "EditPage"
	_edit_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		_edit_page.add_theme_constant_override("margin_" + side, 16)
	add_child(_edit_page)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	_edit_page.add_child(page)
	# Top: name, budget, totals, Save and Back.
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	page.add_child(top)
	_name_edit = LineEdit.new()
	_name_edit.name = "NameEdit"
	_name_edit.custom_minimum_size = Vector2(280, 36)
	_name_edit.text_changed.connect(func(text: String) -> void:
		if not _filling:
			warband.name = text.strip_edges()
			_refresh_status()
	)
	top.add_child(_name_edit)
	_ducats_edit = _number("DucatsEdit", WarbandCheck.DEFAULT_DUCATS)
	_glory_edit = _number("GloryEdit", WarbandCheck.DEFAULT_GLORY)
	for entry: Array in [["Ducats", _ducats_edit], ["Glory", _glory_edit]]:
		var label: Label = UiStyle.label("%s budget:" % entry[0], 15, UiStyle.DIM_COLOUR)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		top.add_child(label)
		top.add_child(entry[1])
		(entry[1] as SpinBox).value_changed.connect(func(_value: float) -> void:
			if not _filling:
				warband.budget_ducats = int(_ducats_edit.value)
				warband.budget_glory = int(_glory_edit.value)
				_refresh()
		)
	_totals = UiStyle.rich(18)
	_totals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_totals.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(_totals)
	var save: Button = UiStyle.button("Save", "SaveButton")
	save.custom_minimum_size = Vector2(110, 38)
	save.pressed.connect(save_warband)
	top.add_child(save)
	var back: Button = UiStyle.button("Back", "EditBackButton")
	back.custom_minimum_size = Vector2(110, 38)
	back.pressed.connect(leave_editor)
	top.add_child(back)
	# Middle: roster, warband, the picked model.
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	_roster_box = _edit_column(columns, "Roster", 0.9)
	_models_box = _edit_column(columns, "Warband", 1.3)
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	columns.add_child(right)
	_build_figure(right)
	_detail_box = _edit_column(right, "", 1.0)
	# Bottom: what is still wrong.
	var bottom: PanelContainer = PanelContainer.new()
	bottom.add_theme_stylebox_override("panel", UiStyle.panel())
	page.add_child(bottom)
	var bottom_box: VBoxContainer = VBoxContainer.new()
	bottom.add_child(bottom_box)
	_problems = UiStyle.rich(15)
	_problems.name = "Problems"
	bottom_box.add_child(_problems)
	_edit_status = UiStyle.rich(15)
	bottom_box.add_child(_edit_status)


## A titled, scrolling column in `parent`; returns the box to fill.
func _edit_column(parent: Container, title: String, ratio: float) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	parent.add_child(panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	if title != "":
		box.set_meta("title", title)
	return box


func _build_figure(parent: Container) -> void:
	_figure_frame = SubViewportContainer.new()
	_figure_frame.name = "FigureFrame"
	_figure_frame.stretch = true
	_figure_frame.custom_minimum_size = Vector2(0, 260)
	parent.add_child(_figure_frame)
	_figure_viewport = SubViewport.new()
	_figure_viewport.own_world_3d = true
	_figure_viewport.transparent_bg = false
	_figure_frame.add_child(_figure_viewport)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.16, 0.18)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.55, 0.58)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	_figure_viewport.add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	_figure_viewport.add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-20), deg_to_rad(200), 0)
	fill.light_energy = 0.4
	_figure_viewport.add_child(fill)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 35.0
	camera.near = 0.02
	camera.position = Vector3(1.6, 1.4, 3.2)
	_figure_viewport.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, 0.75, 0))
	_rim = StandardMaterial3D.new()
	_rim.albedo_color = ModelView.PLAYER_COLOURS[0]
	_figure_frame.visible = false


## Opens `p_warband` in the editor; `saved`: it is the file as it is on disk.
func open_editor(p_warband: Warband, saved: bool) -> void:
	warband = p_warband
	picked = 0 if not warband.entries.is_empty() else -1
	_saved_text = JSON.stringify(warband.to_data()) if saved else ""
	_filling = true
	_name_edit.text = warband.name
	_ducats_edit.value = warband.budget_ducats
	_glory_edit.value = warband.budget_glory
	_filling = false
	_edit_status.text = ""
	_show_page(_edit_page)
	_refresh()


func is_unsaved() -> bool:
	return warband != null and JSON.stringify(warband.to_data()) != _saved_text


func leave_editor() -> void:
	if not is_unsaved():
		_close_editor()
		return
	_ask("Leave %s without saving? Your changes are lost." % warband.name, "Leave", _close_editor)


func _close_editor() -> void:
	warband = null
	_show_figure(null)
	show_list()


func save_warband() -> void:
	if warband.name == "":
		_edit_status.text = Session.bad("Give the warband a name before saving.")
		return
	var path: String = warband.path if can_write(warband.path) else _new_path(warband.name)
	var error: String = warband.save(path)
	if error != "":
		_edit_status.text = Session.bad(error)
		return
	_saved_text = JSON.stringify(warband.to_data())
	var legal: bool = check.is_legal()
	_edit_status.text = "Saved to %s%s." % [ProjectSettings.globalize_path(path), "" if legal else ", marked not legal: it cannot be picked for a match until the problems are fixed"]
	list_pick = -1
	_refresh_status()


## The roster unit `unit_id` added as a new model, picked.
func add_model(unit_id: StringName) -> void:
	var entry: Warband.Entry = Warband.Entry.new()
	entry.unit_id = unit_id
	var unit: Unit = rules.units.get_unit(unit_id)
	if unit != null and not unit.kit_options.is_empty():
		for id: Variant in unit.kit_options[0]["items"]:
			entry.items.append(StringName(String(id)))
	warband.entries.append(entry)
	picked = warband.entries.size() - 1
	_refresh()


func copy_model(index: int) -> void:
	var source: Warband.Entry = warband.entries[index]
	var entry: Warband.Entry = Warband.Entry.new()
	entry.unit_id = source.unit_id
	entry.items = source.items.duplicate()
	entry.upgrades = source.upgrades.duplicate()
	entry.ammunition = source.ammunition.duplicate()
	entry.name = source.name
	warband.entries.insert(index + 1, entry)
	# Fireteams name models by index: those after the copy move down one.
	var teams: Array[Vector2i] = []
	for pair: Vector2i in warband.fireteams:
		teams.append(Vector2i(pair.x + (1 if pair.x > index else 0), pair.y + (1 if pair.y > index else 0)))
	warband.fireteams = teams
	picked = index + 1
	_refresh()


func remove_model(index: int) -> void:
	warband.entries.remove_at(index)
	var teams: Array[Vector2i] = []
	for pair: Vector2i in warband.fireteams:
		if pair.x == index or pair.y == index:
			continue
		teams.append(Vector2i(pair.x - (1 if pair.x > index else 0), pair.y - (1 if pair.y > index else 0)))
	warband.fireteams = teams
	picked = mini(picked, warband.entries.size() - 1)
	_refresh()


## Brief 023: buys or drops upgrade `upgrade_id` (Trench Mole) for the picked model.
## Brief 024: an ability with several options (the Legionnaire's Ranged or
## Melee) keeps only the one picked.
func toggle_upgrade(upgrade_id: StringName) -> void:
	var entry: Warband.Entry = warband.entries[picked]
	if entry.upgrades.has(upgrade_id):
		entry.upgrades.erase(upgrade_id)
	else:
		var unit: Unit = rules.units.get_unit(entry.unit_id)
		var by: Ability = unit.upgrade_ability(upgrade_id) if unit != null else null
		if by != null:
			for other: StringName in by.upgrade_ids():
				entry.upgrades.erase(other)
		entry.upgrades.append(upgrade_id)
	_refresh()


## Brief 024: puts ammunition `ammo_id` on weapon `weapon_id` (&"": on none yet).
func assign_ammunition(ammo_id: StringName, weapon_id: StringName) -> void:
	var entry: Warband.Entry = warband.entries[picked]
	if weapon_id == &"":
		entry.ammunition.erase(ammo_id)
	else:
		entry.ammunition[ammo_id] = weapon_id
	_refresh()


## The index of the model in a Fireteam with model `index`, or -1.
func fireteam_partner(index: int) -> int:
	for pair: Vector2i in warband.fireteams:
		if pair.x == index:
			return pair.y
		if pair.y == index:
			return pair.x
	return -1


## Brief 023: puts the picked model in a Fireteam with model `partner`
## (-1: in none). Either model leaves any Fireteam it was in.
func set_fireteam(partner: int) -> void:
	var teams: Array[Vector2i] = []
	for pair: Vector2i in warband.fireteams:
		if pair.x != picked and pair.y != picked and pair.x != partner and pair.y != partner:
			teams.append(pair)
	if partner >= 0 and partner != picked:
		teams.append(Vector2i(mini(picked, partner), maxi(picked, partner)))
	warband.fireteams = teams
	_refresh()


func add_item(item_id: StringName) -> void:
	warband.entries[picked].items.append(item_id)
	_refresh()


func remove_item(item_id: StringName) -> void:
	var entry: Warband.Entry = warband.entries[picked]
	entry.items.erase(item_id)
	# Brief 024: ammunition goes with the item, or off a weapon that went.
	if not entry.items.has(item_id):
		entry.ammunition.erase(item_id)
		for ammo: Variant in entry.ammunition.keys():
			if StringName(String(entry.ammunition[ammo])) == item_id:
				entry.ammunition.erase(ammo)
	_refresh()


## Swaps the picked model's fixed kit for kit option `option`.
func choose_kit(option: int) -> void:
	var entry: Warband.Entry = warband.entries[picked]
	var unit: Unit = rules.units.get_unit(entry.unit_id)
	for each: Dictionary in unit.kit_options:
		for id: Variant in each["items"]:
			entry.items.erase(StringName(String(id)))
	var chosen: Array[StringName] = []
	for id: Variant in unit.kit_options[option]["items"]:
		chosen.append(StringName(String(id)))
	entry.items = chosen + entry.items
	_refresh()


func _refresh() -> void:
	check = WarbandCheck.run(warband, rules.units, rules.items)
	_fill_roster()
	_fill_models()
	_fill_detail()
	_refresh_status()
	_show_figure(warband.entries[picked] if picked >= 0 else null)


## Totals and problems only (typing a name keeps its field's focus).
func _refresh_status() -> void:
	check = WarbandCheck.run(warband, rules.units, rules.items)
	var ducats_colour: Color = UiStyle.BAD_COLOUR if check.ducats > check.budget_ducats else UiStyle.TEXT_COLOUR
	var glory_colour: Color = UiStyle.BAD_COLOUR if check.glory > check.budget_glory else UiStyle.TEXT_COLOUR
	_totals.text = "[b][color=%s]%d / %d ducats[/color][/b]   [color=%s]%d / %d glory[/color]   %d model%s%s" % [
		ducats_colour.to_html(false), check.ducats, check.budget_ducats, glory_colour.to_html(false), check.glory, check.budget_glory,
		warband.size(), "" if warband.size() == 1 else "s", "   [color=#%s](unsaved)[/color]" % UiStyle.GOLD_COLOUR.to_html(false) if is_unsaved() else "",
	]
	var problems: PackedStringArray = check.all_problems(warband.labels(rules.units))
	if problems.is_empty():
		_problems.text = "[color=%s]Legal: it can be picked for a match.[/color]" % UiStyle.GOOD_COLOUR.to_html(false)
	else:
		var lines: PackedStringArray = PackedStringArray(["[color=%s][b]Not legal yet[/b] (it can be saved, but not picked for a match):[/color]" % UiStyle.BAD_COLOUR.to_html(false)])
		for problem: String in problems:
			lines.append("• " + problem)
		_problems.text = "\n".join(lines)


func _clear(box: VBoxContainer) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if box.has_meta("title"):
		box.add_child(UiStyle.label(String(box.get_meta("title")), 20, UiStyle.GOLD_COLOUR))


func _fill_roster() -> void:
	_clear(_roster_box)
	var ids: Array[StringName] = []
	for unit_id: StringName in warband.faction.units:
		if rules.units.has(unit_id):
			ids.append(unit_id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return rules.units.get_unit(a).name < rules.units.get_unit(b).name)
	for unit_id: StringName in ids:
		var roster: Faction.UnitEntry = warband.faction.units[unit_id]
		var unit: Unit = rules.units.get_unit(unit_id)
		var count: int = check.unit_counts.get(unit_id, 0)
		var row: HBoxContainer = HBoxContainer.new()
		_roster_box.add_child(row)
		var limits: String = "%d–%s" % [roster.min_count, "any" if roster.max_count < 0 else str(roster.max_count)]
		var short: bool = count < roster.min_count or (roster.max_count >= 0 and count > roster.max_count)
		var text: RichTextLabel = UiStyle.rich(15)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.text = "[b]%s[/b]  %d ducats\n[color=%s]have %d (%s)[/color]" % [
			unit.name, WarbandCheck.unit_cost(warband.faction, unit_id, rules.units),
			(UiStyle.BAD_COLOUR if short else UiStyle.DIM_COLOUR).to_html(false), count, limits]
		row.add_child(text)
		var add: Button = UiStyle.button("Add", "Add_%s" % unit_id)
		add.custom_minimum_size = Vector2(60, 34)
		if roster.max_count >= 0 and count >= roster.max_count:
			add.disabled = true
			add.tooltip_text = "%s: at most %d per warband, you have %d." % [unit.name, roster.max_count, count]
		var id: StringName = unit_id
		add.pressed.connect(func() -> void: add_model(id))
		row.add_child(add)


func _fill_models() -> void:
	_clear(_models_box)
	if warband.entries.is_empty():
		_models_box.add_child(UiStyle.label("No models yet: Add one from the roster.", 15, UiStyle.DIM_COLOUR))
	for i: int in warband.entries.size():
		var entry: Warband.Entry = warband.entries[i]
		var unit: Unit = rules.units.get_unit(entry.unit_id)
		var model: WarbandCheck.ModelCheck = check.models[i]
		var panel: PanelContainer = PanelContainer.new()
		var border: Color = UiStyle.GOLD_COLOUR if i == picked else (UiStyle.BAD_COLOUR.darkened(0.3) if not model.problems.is_empty() else Color(0.3, 0.3, 0.34))
		var style: StyleBoxFlat = UiStyle.panel(border)
		style.set_content_margin_all(6)
		panel.add_theme_stylebox_override("panel", style)
		_models_box.add_child(panel)
		var box: VBoxContainer = VBoxContainer.new()
		panel.add_child(box)
		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		box.add_child(top)
		var index: int = i
		var pick: Button = UiStyle.button("%d. %s" % [i + 1, unit.name], "Model%d" % i)
		pick.toggle_mode = true
		pick.set_pressed_no_signal(i == picked)
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.custom_minimum_size = Vector2(170, 32)
		pick.pressed.connect(func() -> void:
			picked = index
			_refresh()
		)
		top.add_child(pick)
		var name_edit: LineEdit = LineEdit.new()
		name_edit.name = "ModelName%d" % i
		name_edit.placeholder_text = "name (optional)"
		name_edit.text = entry.name
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_edit.text_changed.connect(func(text: String) -> void:
			warband.entries[index].name = text.strip_edges()
			_refresh_status()
		)
		top.add_child(name_edit)
		var cost: Label = UiStyle.label(_model_cost_text(model), 15)
		cost.autowrap_mode = TextServer.AUTOWRAP_OFF
		top.add_child(cost)
		for entry_button: Array in [["Copy", "CopyModel%d" % i, copy_model], ["Remove", "RemoveModel%d" % i, remove_model]]:
			var button: Button = UiStyle.button(entry_button[0], entry_button[1])
			var action: Callable = entry_button[2]
			button.pressed.connect(func() -> void: action.call(index))
			top.add_child(button)
		var items: RichTextLabel = UiStyle.rich(14)
		var names: PackedStringArray = PackedStringArray()
		for item_id: StringName in unit.pre_equipped + entry.items:
			var item: Weapon = rules.items.get_item(item_id)
			names.append(item.name if item != null else String(item_id))
		for upgrade: StringName in entry.upgrades:
			var ability: Ability = unit.upgrade_ability(upgrade)
			names.append("[%s]" % (ability.upgrade_option_label(upgrade) if ability != null else String(upgrade)))
		for ammo: Variant in entry.ammunition:
			names.append("[%s on %s]" % [_item_name(StringName(String(ammo))), _item_name(StringName(String(entry.ammunition[ammo])))])
		var partner: int = fireteam_partner(i)
		if partner >= 0:
			names.append("Fireteam with %d" % (partner + 1))
		items.text = "[color=%s]%s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), ", ".join(names) if not names.is_empty() else "no items"]
		for problem: String in model.problems:
			items.text += "\n[color=%s]%s[/color]" % [UiStyle.BAD_COLOUR.to_html(false), problem]
		box.add_child(items)


static func _model_cost_text(model: WarbandCheck.ModelCheck) -> String:
	return "%d d%s" % [model.ducats, " + %d g" % model.glory if model.glory > 0 else ""]


func _fill_detail() -> void:
	_clear(_detail_box)
	if picked < 0:
		_detail_box.add_child(UiStyle.label("Pick a model to equip it.", 15, UiStyle.DIM_COLOUR))
		return
	var entry: Warband.Entry = warband.entries[picked]
	var unit: Unit = rules.units.get_unit(entry.unit_id)
	_detail_box.add_child(UiStyle.label("%d. %s" % [picked + 1, entry.name if entry.name != "" else unit.name], 20, UiStyle.GOLD_COLOUR))
	var tags: Label = UiStyle.label(", ".join(unit.tag_texts()), 14, UiStyle.DIM_COLOUR)
	_detail_box.add_child(tags)
	# What it always carries, and its fixed kit.
	for item_id: StringName in unit.pre_equipped:
		_detail_box.add_child(UiStyle.label("%s — always carried, free" % _item_name(item_id), 15))
	var kit: Array[StringName] = unit.kit_items(entry.items)
	if not unit.kit_options.is_empty():
		var kit_row: HBoxContainer = HBoxContainer.new()
		kit_row.add_theme_constant_override("separation", 6)
		_detail_box.add_child(kit_row)
		kit_row.add_child(UiStyle.label("Kit:", 15))
		for i: int in unit.kit_options.size():
			var option: Dictionary = unit.kit_options[i]
			var names: PackedStringArray = PackedStringArray()
			var chosen: bool = not kit.is_empty()
			for id: Variant in option["items"]:
				names.append(_item_name(StringName(String(id))))
				if not kit.has(StringName(String(id))):
					chosen = false
			var button: Button = UiStyle.button("%s (+%d)" % [" + ".join(names), WarbandCheck.amount(option.get("cost", 0))], "Kit%d" % i)
			button.toggle_mode = true
			button.set_pressed_no_signal(chosen)
			var index: int = i
			button.pressed.connect(func() -> void: choose_kit(index))
			kit_row.add_child(button)
	# Brief 023: upgrades its unit offers (Trench Mole), and its Fireteam.
	# Brief 024: one button per option (the Legionnaire: Ranged or Melee).
	for ability: Ability in unit.upgrade_abilities():
		for upgrade_id: StringName in ability.upgrade_ids():
			var text: String = ability.upgrade_option_label(upgrade_id)
			var upgrade: Button = UiStyle.button("%s (+%d ducats)" % [text, ability.upgrade_cost()], "Upgrade_%s" % upgrade_id)
			upgrade.toggle_mode = true
			upgrade.set_pressed_no_signal(entry.upgrades.has(upgrade_id))
			upgrade.tooltip_text = ability.meaning
			var chosen_id: StringName = upgrade_id
			upgrade.pressed.connect(func() -> void: toggle_upgrade(chosen_id))
			_detail_box.add_child(upgrade)
	# Brief 024: which weapon each ammunition it carries goes on.
	var carried: Array[StringName] = unit.pre_equipped + entry.items
	for ammo_id: StringName in entry.items:
		var ammo: Weapon = rules.items.get_item(ammo_id)
		if not Ammunition.is_ammunition(ammo):
			continue
		var ammo_row: HBoxContainer = HBoxContainer.new()
		ammo_row.add_theme_constant_override("separation", 6)
		_detail_box.add_child(ammo_row)
		ammo_row.add_child(UiStyle.label("%s on:" % ammo.name, 15))
		var weapon_pick: OptionButton = OptionButton.new()
		weapon_pick.name = "AmmunitionPick_%s" % ammo_id
		weapon_pick.add_item("choose a weapon")
		weapon_pick.set_item_metadata(0, "")
		for weapon_id: StringName in Ammunition.allowed_weapons(ammo, carried, rules.items):
			weapon_pick.add_item(_item_name(weapon_id))
			weapon_pick.set_item_metadata(weapon_pick.item_count - 1, String(weapon_id))
			if StringName(String(entry.ammunition.get(ammo_id, ""))) == weapon_id:
				weapon_pick.select(weapon_pick.item_count - 1)
		weapon_pick.tooltip_text = ammo.describe()
		var for_ammo: StringName = ammo_id
		weapon_pick.item_selected.connect(func(position: int) -> void:
			assign_ammunition(for_ammo, StringName(String(weapon_pick.get_item_metadata(position))))
		)
		ammo_row.add_child(weapon_pick)
	if warband.faction != null and warband.faction.fireteams > 0:
		var team_row: HBoxContainer = HBoxContainer.new()
		team_row.add_theme_constant_override("separation", 6)
		_detail_box.add_child(team_row)
		team_row.add_child(UiStyle.label("Fireteam with:", 15))
		var team_pick: OptionButton = OptionButton.new()
		team_pick.name = "FireteamPick"
		team_pick.add_item("none", 0)
		for i: int in warband.entries.size():
			if i == picked:
				continue
			var other: Warband.Entry = warband.entries[i]
			var other_unit: Unit = rules.units.get_unit(other.unit_id)
			team_pick.add_item("%d. %s" % [i + 1, other.name if other.name != "" else (other_unit.name if other_unit != null else String(other.unit_id))], i + 1)
		team_pick.select(team_pick.get_item_index(fireteam_partner(picked) + 1))
		team_pick.tooltip_text = "Up to %d Fireteams of 2 models: they activate together." % warband.faction.fireteams
		team_pick.item_selected.connect(func(position: int) -> void: set_fireteam(team_pick.get_item_id(position) - 1))
		team_row.add_child(team_pick)
	# What it took.
	_detail_box.add_child(UiStyle.label("Carries", 17, UiStyle.GOLD_COLOUR))
	var bought: int = 0
	for item_id: StringName in entry.items:
		if kit.has(item_id):
			continue
		bought += 1
		var row: HBoxContainer = HBoxContainer.new()
		_detail_box.add_child(row)
		var label: Label = UiStyle.label("%s — %s" % [_item_name(item_id), _price_text(entry.unit_id, item_id)], 15)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var remove: Button = UiStyle.button("Remove", "RemoveItem_%s" % item_id)
		var id: StringName = item_id
		remove.pressed.connect(func() -> void: remove_item(id))
		row.add_child(remove)
	if bought == 0:
		_detail_box.add_child(UiStyle.label("nothing bought yet", 14, UiStyle.DIM_COLOUR))
	# What it may take, by category.
	_detail_box.add_child(UiStyle.label("Armoury", 17, UiStyle.GOLD_COLOUR))
	var ids: Array[StringName] = []
	for item_id: StringName in warband.faction.items:
		if rules.items.has(item_id):
			ids.append(item_id)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var item_a: Weapon = rules.items.get_item(a)
		var item_b: Weapon = rules.items.get_item(b)
		return item_a.name < item_b.name if item_a.kind == item_b.kind else item_a.kind < item_b.kind
	)
	var shown_kind: int = -1
	for item_id: StringName in ids:
		var item: Weapon = rules.items.get_item(item_id)
		if item.kind != shown_kind:
			shown_kind = item.kind
			_detail_box.add_child(UiStyle.label(Weapon.kind_name(item.kind).capitalize(), 14, UiStyle.DIM_COLOUR))
		var refusal: String = WarbandCheck.item_refusal(warband, check, picked, item_id, rules.units, rules.items)
		var button: Button = UiStyle.button("%s — %s" % [item.name, _price_text(entry.unit_id, item_id)], "Item_%s" % item_id)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = refusal != ""
		var tip: String = item.describe()
		var restrictions: String = LoadoutRule.texts(warband.faction.items[item_id].restrictions, rules.items)
		if restrictions != "":
			tip += "\n%s" % restrictions
		button.tooltip_text = "%s\n\nCannot take it: %s" % [tip, refusal] if refusal != "" else tip
		var id: StringName = item_id
		button.pressed.connect(func() -> void: add_item(id))
		_detail_box.add_child(button)


func _item_name(item_id: StringName) -> String:
	var item: Weapon = rules.items.get_item(item_id)
	return item.name if item != null else String(item_id)


func _price_text(unit_id: StringName, item_id: StringName) -> String:
	var price: Array = WarbandCheck.item_cost(warband.faction, unit_id, item_id, rules.items)
	return "%d %s" % [price[0], price[1]]


## The figure of `entry` (brief 020), drawn with its ranged set; hidden when
## its unit has no figure here.
func _show_figure(entry: Warband.Entry) -> void:
	var unit: Unit = rules.units.get_unit(entry.unit_id) if entry != null else null
	var key: String = "" if unit == null else "%s:%s" % [unit.id, ",".join(entry.items)]
	if key == _figure_key:
		return
	_figure_key = key
	if _figure != null:
		_figure_viewport.remove_child(_figure)
		_figure.queue_free()
		_figure = null
	if unit != null and library.unit_ids().has(unit.id):
		var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, unit.base_for(entry.items, rules.items))
		model.unit = unit
		model.weapons = unit.pre_equipped + entry.items
		_figure = FigureView.create(model, rules.items, library, _rim, false)
	if _figure != null:
		_figure_viewport.add_child(_figure)
	_figure_frame.visible = _figure != null
