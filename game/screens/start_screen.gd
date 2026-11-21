class_name StartScreen
extends Control
## The start screen (brief 012; a plain placeholder menu, the designer will
## redo it): New game → pick a scenario and a warband for each player →
## Start; Test table opens the development sandbox (data/tables/
## height_test_table.json); Quit. Warbands are the files in data/warbands/
## and, when present, data/private/warbands/. Starting swaps this screen
## for the table scene (main.tscn) with the picks.

const MAIN_SCENE: String = "res://game/main.tscn"
const START_SCENE: String = "res://game/screens/start_screen.tscn"

var scenario_paths: PackedStringArray = PackedStringArray()
var warband_paths: PackedStringArray = PackedStringArray()
## The picks: an index into scenario_paths, and into warband_paths per player.
var scenario_pick: int = 0
var warband_picks: Array[int] = [0, 1]

var _menu: VBoxContainer
var _setup: PanelContainer
var _scenario_box: VBoxContainer
var _warband_boxes: Array[VBoxContainer] = []
var _seed: LineEdit
var _error: RichTextLabel
var _scenario_names: PackedStringArray = PackedStringArray()
var _warband_names: PackedStringArray = PackedStringArray()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.1, 0.09, 0.08)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_load_choices()
	_build_menu()
	_build_setup()


func _load_choices() -> void:
	var errors: PackedStringArray = PackedStringArray()
	for path: String in Scenario.files():
		var scenario: Scenario = Scenario.load_file(path, errors)
		if scenario != null:
			scenario_paths.append(path)
			_scenario_names.append(scenario.name)
	var rules: Ruleset = Ruleset.standard()
	for path: String in Warband.files():
		var warband: Warband = Warband.load_file(path, rules.units, rules.items, errors)
		if warband != null:
			warband_paths.append(path)
			_warband_names.append("%s (%d models)%s" % [warband.name, warband.size(), " — private" if warband.private else ""])
	for error: String in errors:
		push_warning("StartScreen: %s" % error)
	# Claim No Man's Land first: it is the one players use.
	var claim: int = scenario_paths.find("res://data/scenarios/claim_no_mans_land.json")
	scenario_pick = maxi(claim, 0)
	warband_picks = [0, mini(1, warband_paths.size() - 1)]


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.name = "Menu"
	_menu.add_theme_constant_override("separation", 14)
	_menu.custom_minimum_size = Vector2(360, 0)
	add_child(_menu)
	var title: Label = UiStyle.label("Trench Crusade Simulator", 40, UiStyle.GOLD_COLOUR)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(title)
	for entry: Array in [["New game", "NewGameButton", show_setup], ["Test table", "TestTableButton", open_test_table], ["Quit", "QuitButton", quit]]:
		var button: Button = UiStyle.button(entry[0], entry[1])
		button.custom_minimum_size = Vector2(360, 48)
		button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(entry[2])
		_menu.add_child(button)


func _build_setup() -> void:
	_setup = PanelContainer.new()
	_setup.name = "Setup"
	_setup.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.4)))
	_setup.visible = false
	add_child(_setup)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_setup.add_child(box)
	box.add_child(UiStyle.label("New game", 28, UiStyle.GOLD_COLOUR))
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	box.add_child(columns)
	_scenario_box = _column(columns, "Scenario")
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
	var back: Button = UiStyle.button("Back", "BackButton")
	back.custom_minimum_size = Vector2(140, 42)
	back.pressed.connect(func() -> void:
		_setup.visible = false
		_menu.visible = true
	)
	row.add_child(back)
	var start: Button = UiStyle.button("Start", "StartButton")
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


func _process(_delta: float) -> void:
	_menu.position = (size - _menu.get_combined_minimum_size()) / 2.0
	_setup.size = Vector2.ZERO
	_setup.position = (size - _setup.get_combined_minimum_size()) / 2.0


func _refresh_picks() -> void:
	_fill(_scenario_box, _scenario_names, "Scenario", scenario_pick, func(i: int) -> void:
		scenario_pick = i
		_refresh_picks()
	)
	for player: int in 2:
		var owner: int = player
		_fill(_warband_boxes[player], _warband_names, "Warband%d_" % player, warband_picks[player], func(i: int) -> void:
			warband_picks[owner] = i
			_refresh_picks()
		)


## Toggle buttons for `names` under the column's heading, `picked` pressed.
func _fill(column: VBoxContainer, names: PackedStringArray, prefix: String, picked: int, on_pick: Callable) -> void:
	for i: int in range(column.get_child_count() - 1, 0, -1):
		var child: Node = column.get_child(i)
		column.remove_child(child)
		child.queue_free()
	for i: int in names.size():
		var button: Button = UiStyle.button(names[i], "%s%d" % [prefix, i])
		button.toggle_mode = true
		button.set_pressed_no_signal(i == picked)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var index: int = i
		button.pressed.connect(func() -> void: on_pick.call(index))
		column.add_child(button)


func show_setup() -> void:
	_menu.visible = false
	_setup.visible = true


## The match the picks make: {"scenario", "warbands", "seed"}.
func config() -> Dictionary:
	return {
		"scenario": scenario_paths[scenario_pick],
		"warbands": PackedStringArray([warband_paths[warband_picks[0]], warband_paths[warband_picks[1]]]),
		"seed": int(_seed.text) if _seed.text.is_valid_int() else 1,
	}


func start_game() -> void:
	if scenario_paths.is_empty() or warband_paths.is_empty():
		_error.text = Session.bad("No scenario or warband files were found.")
		return
	var main: Node = load(MAIN_SCENE).instantiate()
	main.set("match_config", config())
	_swap_to(main)


func open_test_table() -> void:
	_swap_to(load(MAIN_SCENE).instantiate())


func quit() -> void:
	get_tree().quit()


## Replaces this screen with `scene` as the current scene.
func _swap_to(scene: Node) -> void:
	var tree: SceneTree = get_tree()
	tree.root.add_child(scene)
	tree.current_scene = scene
	queue_free()
