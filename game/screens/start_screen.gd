class_name StartScreen
extends Control
## The start screen (brief 012; a plain placeholder menu, the designer will
## redo it): Local game (hot seat) → pick a scenario, a map (brief 016: the
## files of data/maps/ and data/private/maps/) and a warband for each player →
## Start; Test table opens the development sandbox (data/tables/
## height_test_table.json); Fitting room (brief 020b); Warbands (brief 022, the
## builder); Quit. Warbands are the files in data/warbands/ and, when present,
## data/private/warbands/ and user://warbands/; one WarbandCheck finds a
## problem with is listed but cannot be picked. Starting swaps this screen
## for the table scene (main.tscn) with the picks.
## Brief 025: the main menu matches the owner's mockup: the painted background,
## the title card and five picture buttons (MenuStyle). PLAY opens the game
## entries, WARBAND BUILDER the builder, RULES COMPENDIUM and OPTIONS
## placeholder pages (Options holds Test table and Fitting room), EXIT quits.

const MAIN_SCENE: String = "res://game/main.tscn"
const START_SCENE: String = "res://game/screens/start_screen.tscn"
const FITTING_SCENE: String = "res://game/screens/fitting_room.tscn"
const BUILDER_SCENE: String = "res://game/screens/warband_builder.tscn"

var scenario_paths: PackedStringArray = PackedStringArray()
var map_paths: PackedStringArray = PackedStringArray()
var warband_paths: PackedStringArray = PackedStringArray()
## The picks: an index into scenario_paths and map_paths, and into warband_paths per player.
var scenario_pick: int = 0
var map_pick: int = 0
var warband_picks: Array[int] = [0, 1]

## The mockup's size: the title and the pages are laid out in these units and
## scaled to fit the window.
const MENU_SIZE: Vector2 = Vector2(2000, 1125)
const TITLE_CENTRE: Vector2 = Vector2(1000, 175)
const PAGES_TOP: Vector2 = Vector2(1000, 433)

## A test seam: when set, called with the scene to swap to (null to quit)
## instead of swapping or quitting.
var swap_hook: Callable = Callable()

var _stage: Control
var _build: Label
var _main_page: VBoxContainer
var _play_page: VBoxContainer
var _rules_page: VBoxContainer
var _options_page: VBoxContainer
var _pages: Array[VBoxContainer] = []
var _setup: PanelContainer
var _scenario_box: VBoxContainer
var _map_box: VBoxContainer
var _host_map_box: VBoxContainer
var _map_names: PackedStringArray = PackedStringArray()
var _map_sizes: Array[Vector2] = []
var _scenario_sizes: Array[Vector2] = []
var _warband_boxes: Array[VBoxContainer] = []
var _seed: LineEdit
var _error: RichTextLabel
var _scenario_names: PackedStringArray = PackedStringArray()
var _warband_names: PackedStringArray = PackedStringArray()
## Why a listed warband cannot be picked (brief 022: it is not legal), by index.
var _warband_refused: Dictionary[int, String] = {}
## Online lobby (brief 015).
var net: NetMatch = null
var _host_panel: PanelContainer
var _join_panel: PanelContainer
var _load_panel: PanelContainer
var _host_scenario_box: VBoxContainer
var _host_warband_box: VBoxContainer
var _join_warband_box: VBoxContainer
var _saves_box: VBoxContainer
var _host_port: LineEdit
var _join_address: LineEdit
var _join_port: LineEdit
var _load_port: LineEdit
var _host_status: RichTextLabel
var _join_status: RichTextLabel
var _load_status: RichTextLabel
var host_warband: int = 0
var join_warband: int = 0
var save_paths: PackedStringArray = PackedStringArray()
var save_pick: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background: TextureRect = TextureRect.new()
	background.name = "Background"
	background.texture = MenuStyle.art("background.jpg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	_load_choices()
	_build_menu()
	_build_setup()
	_build_online()


func _load_choices() -> void:
	var errors: PackedStringArray = PackedStringArray()
	for path: String in Scenario.files():
		var scenario: Scenario = Scenario.load_file(path, errors)
		if scenario != null:
			scenario_paths.append(path)
			_scenario_names.append(scenario.name)
			_scenario_sizes.append(Vector2(scenario.table_width, scenario.table_depth))
	for path: String in GameMap.files():
		var map: GameMap = GameMap.load_file(path, errors)
		if map != null:
			map_paths.append(path)
			_map_names.append("%s (%s\" × %s\")%s" % [map.name, map.table_width, map.table_depth, " — private" if map.private else ""])
			_map_sizes.append(Vector2(map.table_width, map.table_depth))
	var rules: Ruleset = Ruleset.standard()
	for path: String in Warband.files():
		var warband: Warband = Warband.load_file(path, rules.units, rules.items, errors, false)
		if warband != null:
			var cost: String = ""
			if warband.faction != null:
				cost = ", %d/%d ducats" % [WarbandCheck.run(warband, rules.units, rules.items).ducats, warband.budget_ducats]
			if not warband.problems.is_empty():
				_warband_refused[warband_paths.size()] = "Not legal (fix it under Warbands):
%s" % "
".join(warband.problems)
			warband_paths.append(path)
			_warband_names.append("%s (%d models%s)%s%s" % [warband.name, warband.size(), cost, " — private" if warband.private else "",
				" — NOT LEGAL" if not warband.problems.is_empty() else ""])
	for error: String in errors:
		push_warning("StartScreen: %s" % error)
	# Claim No Man's Land first: it is the one players use.
	var claim: int = scenario_paths.find("res://data/scenarios/claim_no_mans_land.json")
	scenario_pick = maxi(claim, 0)
	map_pick = maxi(map_paths.find("res://data/maps/no_mans_land.json"), 0)
	var legal: Array[int] = []
	for i: int in warband_paths.size():
		if not _warband_refused.has(i):
			legal.append(i)
	warband_picks = [legal[0] if not legal.is_empty() else 0, legal[mini(1, legal.size() - 1)] if not legal.is_empty() else 0]
	host_warband = warband_picks[0]
	join_warband = warband_picks[0]


func _build_menu() -> void:
	_stage = Control.new()
	_stage.name = "Menu"
	_stage.size = MENU_SIZE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	var title: TextureRect = TextureRect.new()
	title.name = "Title"
	title.texture = MenuStyle.art("title.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.size = title.texture.get_size() * MenuArtButton.ART_SCALE
	title.position = TITLE_CENTRE - title.size / 2.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(title)
	_main_page = _page("MainPage")
	for entry: Array in [["play", "PlayButton", show_play], ["warband_builder", "WarbandsButton", open_builder],
			["rules_compendium", "RulesButton", show_rules], ["options", "OptionsButton", show_options], ["exit", "QuitButton", quit]]:
		var button: MenuArtButton = MenuStyle.art_button(entry[0], entry[1])
		button.pressed.connect(entry[2])
		_main_page.add_child(button)
	_play_page = _page("PlayPage")
	_play_page.add_child(MenuStyle.art_heading("play"))
	_page_buttons(_play_page, [["Local game", "NewGameButton", show_setup], ["Host online game", "HostButton", show_host],
		["Join online game", "JoinButton", show_join], ["Load saved game", "LoadButton", show_load]])
	_rules_page = _page("RulesPage")
	_rules_page.add_child(MenuStyle.art_heading("rules_compendium"))
	_rules_page.add_child(MenuStyle.heading("Coming soon", 44))
	_page_buttons(_rules_page, [])
	_options_page = _page("OptionsPage")
	_options_page.add_child(MenuStyle.art_heading("options"))
	_options_page.add_child(_interface_size_row())
	_page_buttons(_options_page, [["Test table", "TestTableButton", open_test_table], ["Fitting room", "FittingRoomButton", open_fitting_room]])
	_build = UiStyle.label("Build %s" % BuildInfo.id(), 14, MenuStyle.CREAM)
	_build.name = "BuildLabel"
	_build.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(_build)


## Brief 026b: "Interface size" for the battle screen (Auto, 90% to 150%),
## saved with the graphics settings.
func _interface_size_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InterfaceSizeRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.add_child(MenuStyle.heading("Interface size", 28))
	var pick: OptionButton = OptionButton.new()
	pick.name = "InterfaceSize"
	pick.add_theme_font_size_override("font_size", 22)
	var current: float = GraphicsSettings.interface_choice()
	for value: float in GraphicsSettings.INTERFACE_SIZES:
		pick.add_item("Auto" if value == 0.0 else "%d%%" % roundi(value * 100.0))
		if is_equal_approx(value, current):
			pick.select(pick.item_count - 1)
	pick.tooltip_text = "Size of the battle screen's panels and text. Auto: 100%, larger on a high-DPI screen."
	pick.item_selected.connect(func(index: int) -> void: GraphicsSettings.set_interface_choice(GraphicsSettings.INTERFACE_SIZES[index]))
	row.add_child(pick)
	return row


func _page(node_name: String) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.name = node_name
	page.add_theme_constant_override("separation", 10)
	page.visible = _pages.is_empty()
	_stage.add_child(page)
	_pages.append(page)
	return page


## The page's [text, node name, callable] buttons, then Back to the main page.
func _page_buttons(page: VBoxContainer, entries: Array) -> void:
	for entry: Array in entries + [["Back", "BackButton", show_page.bind(_main_page)]]:
		var button: Button = MenuStyle.button(entry[0], entry[1], 48)
		button.pressed.connect(entry[2])
		page.add_child(button)


## Shows one menu page (over the background, under the title).
func show_page(page: VBoxContainer) -> void:
	_stage.visible = true
	for each: VBoxContainer in _pages:
		each.visible = each == page
	for panel: PanelContainer in [_setup, _host_panel, _join_panel, _load_panel]:
		panel.visible = false


func show_play() -> void:
	show_page(_play_page)


func show_rules() -> void:
	show_page(_rules_page)


func show_options() -> void:
	show_page(_options_page)


## The page or panel showing now.
func current_page() -> Control:
	for panel: PanelContainer in [_setup, _host_panel, _join_panel, _load_panel]:
		if panel.visible:
			return panel
	for page: VBoxContainer in _pages:
		if page.visible:
			return page
	return null


## Keyboard or controller: the first press with nothing focused focuses the
## page's first button.
func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	if not (event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_focus_prev")):
		return
	var page: Control = current_page()
	if page == null:
		return
	for node: Node in page.find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree() and button.focus_mode != Control.FOCUS_NONE and not button.disabled:
			button.grab_focus()
			get_viewport().set_input_as_handled()
			return


func _build_setup() -> void:
	_setup = PanelContainer.new()
	_setup.name = "Setup"
	_setup.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.4)))
	_setup.visible = false
	add_child(_setup)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_setup.add_child(box)
	box.add_child(MenuStyle.heading("Local game (hot seat)", 32))
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	box.add_child(columns)
	_scenario_box = _column(columns, "Scenario")
	_map_box = _column(columns, "Map")
	for player: int in 2:
		_warband_boxes.append(_column(columns, "%s warband" % UiStyle.player_name(player)))
	var seed_row: HBoxContainer = HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	box.add_child(seed_row)
	var seed_label: Label = UiStyle.label("Seed (same seed and moves, same game):", 16)
	seed_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	seed_row.add_child(seed_label)
	_seed = LineEdit.new()
	_seed.name = "SeedEdit"
	_seed.custom_minimum_size = Vector2(160, 34)
	_seed.text = str(int(Time.get_unix_time_from_system()) % 1000000)
	seed_row.add_child(_seed)
	_error = UiStyle.rich(16)
	box.add_child(_error)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var back: Button = MenuStyle.button("Back", "BackButton", 26)
	back.custom_minimum_size = Vector2(140, 42)
	back.pressed.connect(back_to_menu)
	row.add_child(back)
	var start: Button = MenuStyle.button("Start", "StartButton", 26)
	start.custom_minimum_size = Vector2(200, 42)
	start.pressed.connect(start_game)
	row.add_child(start)
	_refresh_picks()


func _column(parent: Container, heading: String) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(300, 0)
	parent.add_child(column)
	var label: RichTextLabel = UiStyle.rich(18)
	label.text = "[b]%s[/b]" % heading
	column.add_child(label)
	return column


func _process(delta: float) -> void:
	var scale_by: float = minf(size.x / MENU_SIZE.x, size.y / MENU_SIZE.y)
	_stage.scale = Vector2(scale_by, scale_by)
	_stage.position = (size - MENU_SIZE * scale_by) / 2.0
	for page: VBoxContainer in _pages:
		page.size = Vector2.ZERO
		page.position = Vector2(PAGES_TOP.x - page.size.x / 2.0, PAGES_TOP.y)
	_build.size = Vector2.ZERO
	_build.position = size - _build.size - Vector2(12, 8)
	for panel: PanelContainer in [_setup, _host_panel, _join_panel, _load_panel]:
		panel.size = Vector2.ZERO
		panel.position = (size - panel.get_combined_minimum_size()) / 2.0
	if net != null:
		net.poll(delta)


func _refresh_picks() -> void:
	_fill(_scenario_box, _scenario_names, "Scenario", scenario_pick, func(i: int) -> void:
		scenario_pick = i
		_refresh_picks()
	)
	_fill(_map_box, _map_names, "Map", map_pick, func(i: int) -> void:
		map_pick = i
		_refresh_picks()
	)
	for player: int in 2:
		var owner: int = player
		_fill(_warband_boxes[player], _warband_names, "Warband%d_" % player, warband_picks[player], func(i: int) -> void:
			warband_picks[owner] = i
			_refresh_picks()
		, _warband_refused)


## Toggle buttons for `names` under the column's heading, `picked` pressed;
## those in `refused` are greyed out, with the reason on hover.
func _fill(column: VBoxContainer, names: PackedStringArray, prefix: String, picked: int, on_pick: Callable, refused: Dictionary[int, String] = {}) -> void:
	for i: int in range(column.get_child_count() - 1, 0, -1):
		var child: Node = column.get_child(i)
		column.remove_child(child)
		child.queue_free()
	for i: int in names.size():
		var button: Button = UiStyle.button(names[i], "%s%d" % [prefix, i])
		button.toggle_mode = true
		button.set_pressed_no_signal(i == picked)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if refused.has(i):
			button.disabled = true
			button.tooltip_text = refused[i]
		var index: int = i
		button.pressed.connect(func() -> void: on_pick.call(index))
		column.add_child(button)


func show_setup() -> void:
	_show_only(_setup)


## The match the picks make: {"scenario", "map", "warbands", "seed"}.
func config() -> Dictionary:
	return {
		"scenario": scenario_paths[scenario_pick],
		"map": map_paths[map_pick],
		"warbands": PackedStringArray([warband_paths[warband_picks[0]], warband_paths[warband_picks[1]]]),
		"seed": int(_seed.text) if _seed.text.is_valid_int() else 1,
	}


func start_game() -> void:
	if scenario_paths.is_empty() or map_paths.is_empty() or warband_paths.is_empty():
		_error.text = Session.bad("No scenario, map or warband files were found.")
		return
	for pick: int in warband_picks:
		if _warband_refused.has(pick):
			_error.text = Session.bad("%s is not legal: fix it under Warbands." % _warband_names[pick])
			return
	var mismatch: String = _size_mismatch()
	if mismatch != "":
		_error.text = Session.bad(mismatch)
		return
	var main: Node = load(MAIN_SCENE).instantiate()
	main.set("match_config", config())
	_swap_to(main)


## Why the picked map does not suit the picked scenario ("" if it does).
func _size_mismatch() -> String:
	var need: Vector2 = _scenario_sizes[scenario_pick]
	var has: Vector2 = _map_sizes[map_pick]
	if need.is_equal_approx(has):
		return ""
	return "%s is played on a %s\" × %s\" table; the map is %s\" × %s\"." % [_scenario_names[scenario_pick], need.x, need.y, has.x, has.y]


func open_test_table() -> void:
	_swap_to(load(MAIN_SCENE).instantiate())


## Brief 022: the warband builder.
func open_builder() -> void:
	_swap_to(load(BUILDER_SCENE).instantiate())


## Brief 020b: placing weapons on the figures by hand.
func open_fitting_room() -> void:
	_swap_to(load(FITTING_SCENE).instantiate())


func quit() -> void:
	if swap_hook.is_valid():
		swap_hook.call(null)
		return
	get_tree().quit()


## Replaces this screen with `scene` as the current scene.
func _swap_to(scene: Node) -> void:
	if swap_hook.is_valid():
		swap_hook.call(scene)
		return
	var tree: SceneTree = get_tree()
	tree.root.add_child(scene)
	tree.current_scene = scene
	queue_free()


# --- Online and saved games (brief 015) -------------------------------------


func _build_online() -> void:
	_host_panel = _panel("HostPanel", "Host online game")
	var host_box: VBoxContainer = _host_panel.get_child(0)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	host_box.add_child(columns)
	_host_scenario_box = _column(columns, "Scenario")
	_host_map_box = _column(columns, "Map")
	_host_warband_box = _column(columns, "Your warband (you are %s)" % UiStyle.player_name(NetMatch.HOST_PLAYER))
	_host_port = _field(host_box, "Port:", str(NetTransport.DEFAULT_PORT), "HostPortEdit")
	_host_status = _status_line(host_box)
	_buttons(host_box, [["Open game", "OpenGameButton", host_game]])

	_join_panel = _panel("JoinPanel", "Join online game")
	var join_box: VBoxContainer = _join_panel.get_child(0)
	_join_address = _field(join_box, "Host address:", "127.0.0.1", "JoinAddressEdit")
	_join_port = _field(join_box, "Port:", str(NetTransport.DEFAULT_PORT), "JoinPortEdit")
	var join_columns: HBoxContainer = HBoxContainer.new()
	join_box.add_child(join_columns)
	_join_warband_box = _column(join_columns, "Your warband (you are %s)" % UiStyle.player_name(NetMatch.CLIENT_PLAYER))
	_join_status = _status_line(join_box)
	_buttons(join_box, [["Join", "JoinGameButton", join_game]])

	_load_panel = _panel("LoadPanel", "Load saved game")
	var load_box: VBoxContainer = _load_panel.get_child(0)
	var load_columns: HBoxContainer = HBoxContainer.new()
	load_box.add_child(load_columns)
	_saves_box = _column(load_columns, "Saved games (newest first)")
	_load_port = _field(load_box, "Port (to host it online):", str(NetTransport.DEFAULT_PORT), "LoadPortEdit")
	_load_status = _status_line(load_box)
	_buttons(load_box, [["Play here (hot seat)", "PlaySaveButton", play_save], ["Host it online", "HostSaveButton", host_save]])
	_refresh_online()


## A hidden panel with a title; its first child is the box to fill.
func _panel(node_name: String, title: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = node_name
	panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.4)))
	panel.visible = false
	add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(MenuStyle.heading(title, 32))
	return panel


func _field(box: VBoxContainer, text: String, value: String, node_name: String) -> LineEdit:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var label: Label = UiStyle.label(text, 16)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(label)
	var edit: LineEdit = LineEdit.new()
	edit.name = node_name
	edit.custom_minimum_size = Vector2(220, 34)
	edit.text = value
	row.add_child(edit)
	return edit


func _status_line(box: VBoxContainer) -> RichTextLabel:
	var status: RichTextLabel = UiStyle.rich(16)
	status.custom_minimum_size = Vector2(620, 0)
	box.add_child(status)
	return status


## Back, then the given [text, node name, callable] buttons.
func _buttons(box: VBoxContainer, entries: Array) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var back: Button = MenuStyle.button("Back", "BackButton", 26)
	back.custom_minimum_size = Vector2(140, 42)
	back.pressed.connect(back_to_menu)
	row.add_child(back)
	for entry: Array in entries:
		var button: Button = MenuStyle.button(entry[0], entry[1], 26)
		button.custom_minimum_size = Vector2(200, 42)
		button.pressed.connect(entry[2])
		row.add_child(button)


func _refresh_online() -> void:
	_fill(_host_scenario_box, _scenario_names, "HostScenario", scenario_pick, func(i: int) -> void:
		scenario_pick = i
		_refresh_online()
	)
	_fill(_host_map_box, _map_names, "HostMap", map_pick, func(i: int) -> void:
		map_pick = i
		_refresh_online()
	)
	_fill(_host_warband_box, _warband_names, "HostWarband", host_warband, func(i: int) -> void:
		host_warband = i
		_refresh_online()
	, _warband_refused)
	_fill(_join_warband_box, _warband_names, "JoinWarband", join_warband, func(i: int) -> void:
		join_warband = i
		_refresh_online()
	, _warband_refused)
	var names: PackedStringArray = PackedStringArray()
	for path: String in save_paths:
		names.append(path.get_file().get_basename())
	_fill(_saves_box, names, "Save", save_pick, func(i: int) -> void:
		save_pick = i
		_refresh_online()
	)


func _show_only(panel: PanelContainer) -> void:
	_stage.visible = false
	for each: PanelContainer in [_setup, _host_panel, _join_panel, _load_panel]:
		each.visible = each == panel


func show_host() -> void:
	_show_only(_host_panel)


func show_join() -> void:
	_show_only(_join_panel)


func show_load() -> void:
	save_paths = SaveGames.files()
	save_pick = 0
	_load_status.text = "" if not save_paths.is_empty() else "No saved games yet (Save game in a match puts one in %s)." % ProjectSettings.globalize_path(SaveGames.FOLDER)
	_refresh_online()
	_show_only(_load_panel)


func back_to_menu() -> void:
	_close_net()
	show_page(_play_page)


func _close_net() -> void:
	if net != null:
		net.close()
		net = null


static func _port_of(edit: LineEdit) -> int:
	return int(edit.text) if edit.text.is_valid_int() and int(edit.text) > 0 and int(edit.text) < 65536 else -1


## The warband file as data (it is sent to the host as it is).
func _warband_data(index: int, errors: PackedStringArray) -> Dictionary:
	var rules: Ruleset = Ruleset.standard()
	var warband: Warband = Warband.load_file(warband_paths[index], rules.units, rules.items, errors)
	return warband.to_data() if warband != null else {}


## Host online game: opens the port and waits for the joiner.
func host_game() -> void:
	var port: int = _port_of(_host_port)
	var errors: PackedStringArray = PackedStringArray()
	if port < 0 or scenario_paths.is_empty() or map_paths.is_empty() or warband_paths.is_empty():
		_host_status.text = Session.bad("Pick a scenario, a map and a warband, and a port from 1 to 65535.")
		return
	if _size_mismatch() != "":
		_host_status.text = Session.bad(_size_mismatch())
		return
	var warband: Dictionary = _warband_data(host_warband, errors)
	if warband.is_empty():
		_host_status.text = Session.bad("; ".join(errors))
		return
	_start_net(NetMatch.Role.HOST, _host_status)
	var error: String = net.host_new(port, scenario_paths[scenario_pick].get_file().get_basename(), map_paths[map_pick].get_file().get_basename(), warband)
	if error != "":
		_host_status.text = Session.bad(error)
		_close_net()


## Join online game: connects and sends this warband.
func join_game() -> void:
	var port: int = _port_of(_join_port)
	var errors: PackedStringArray = PackedStringArray()
	if port < 0 or _join_address.text.strip_edges() == "" or warband_paths.is_empty():
		_join_status.text = Session.bad("Enter the host address and a port from 1 to 65535, and pick a warband.")
		return
	var warband: Dictionary = _warband_data(join_warband, errors)
	if warband.is_empty():
		_join_status.text = Session.bad("; ".join(errors))
		return
	_start_net(NetMatch.Role.CLIENT, _join_status)
	var error: String = net.join(_join_address.text.strip_edges(), port, warband)
	if error != "":
		_join_status.text = Session.bad(error)
		_close_net()


func _picked_save(errors: PackedStringArray) -> Dictionary:
	if save_paths.is_empty():
		errors.append("No saved game picked.")
		return {}
	return SaveGames.read(save_paths[save_pick], errors)


## Load saved game, Play here: the match goes on in hot seat.
func play_save() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var record: Dictionary = _picked_save(errors)
	if record.is_empty() or MatchRecord.build(record, errors) == null:
		_load_status.text = Session.bad("; ".join(errors))
		return
	var main: Node = load(MAIN_SCENE).instantiate()
	main.set("match_config", {"record": record})
	_swap_to(main)


## Load saved game, Host it online: the joiner joins as usual.
func host_save() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var record: Dictionary = _picked_save(errors)
	var port: int = _port_of(_load_port)
	if record.is_empty() or port < 0:
		_load_status.text = Session.bad("; ".join(errors) if not errors.is_empty() else "Pick a port from 1 to 65535.")
		return
	_start_net(NetMatch.Role.HOST, _load_status)
	var error: String = net.host_saved(port, record)
	if error != "":
		_load_status.text = Session.bad(error)
		_close_net()


var _status_target: RichTextLabel = null


func _on_status(text: String) -> void:
	_status_target.text = text


func _start_net(role: NetMatch.Role, status: RichTextLabel) -> void:
	_close_net()
	net = NetMatch.new(role, ENetTransport.new())
	_status_target = status
	net.status.connect(_on_status)
	net.started.connect(_on_started)


## The set-up is there (the joiner got it, or the host made it): to the table.
func _on_started(_notice: String) -> void:
	var main: Node = load(MAIN_SCENE).instantiate()
	main.set("net", net)
	main.set("match_config", {"online": true})
	net.started.disconnect(_on_started)
	net.status.disconnect(_on_status)
	net = null
	_swap_to(main)
