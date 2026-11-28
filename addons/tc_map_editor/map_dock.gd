@tool
extends VBoxContainer
## The "TC Map" dock (brief 016, ruling 4): snapping switches, hex snap and
## its size, the rules view, the scenario overlay, Check, Export map and
## Export kit piece. Acts on the scene open in the editor.

var _output: RichTextLabel
var _scenario: OptionButton
var _scenario_ids: PackedStringArray = PackedStringArray()


func _ready() -> void:
	name = "TC Map"
	custom_minimum_size = Vector2(220, 0)
	add_child(_heading("Trench Crusade map tools"))
	_toggle("Snap: 0.25\" moves, 15° turns", TcMapSettings.snap, func(on: bool) -> void: TcMapSettings.snap = on)
	_toggle("Hex snap (kit pieces: hex centres, 60° turns)", TcMapSettings.hex, func(on: bool) -> void: TcMapSettings.hex = on)
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	var label: Label = Label.new()
	label.text = "Hex size (inches):"
	row.add_child(label)
	var spin: SpinBox = SpinBox.new()
	spin.min_value = 0.5
	spin.max_value = 48.0
	spin.step = 0.25
	spin.value = TcMapSettings.hex_size
	spin.value_changed.connect(func(value: float) -> void: TcMapSettings.hex_size = value)
	row.add_child(spin)
	_toggle("Rules view (collision by tag)", TcMapSettings.rules_view, func(on: bool) -> void:
		TcMapSettings.rules_view = on
		TcMapSettings.redraw_all(get_tree())
	)
	add_child(_heading("Scenario overlay"))
	_scenario = OptionButton.new()
	_scenario.item_selected.connect(_on_scenario)
	add_child(_scenario)
	_fill_scenarios()
	add_child(HSeparator.new())
	_button("Check", _check)
	_button("Export map", _export_map)
	_button("Export kit piece", _export_kit)
	_output = RichTextLabel.new()
	_output.fit_content = true
	_output.selection_enabled = true
	_output.custom_minimum_size = Vector2(200, 160)
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_output)


func _heading(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	return label


func _toggle(text: String, on: bool, changed: Callable) -> void:
	var box: CheckBox = CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.toggled.connect(changed)
	add_child(box)


func _button(text: String, pressed: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.pressed.connect(pressed)
	add_child(button)


func _fill_scenarios() -> void:
	_scenario.clear()
	_scenario_ids = PackedStringArray([""])
	_scenario.add_item("(none)")
	for path: String in Scenario.files():
		_scenario_ids.append(path.get_file().get_basename())
		_scenario.add_item(path.get_file().get_basename())


func _map_root() -> MapRoot:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root is MapRoot:
		return root
	_show(["[color=orange]Open a map scene (its root must be a MapRoot node).[/color]"])
	return null


func _on_scenario(index: int) -> void:
	var root: MapRoot = _map_root()
	if root != null:
		root.scenario_overlay = _scenario_ids[index]


func _check() -> void:
	var root: MapRoot = _map_root()
	if root == null:
		return
	var problems: PackedStringArray = MapExporter.check(root)
	if problems.is_empty():
		_show(["[color=green]Check: no problems found.[/color]"])
	else:
		var lines: Array = ["[b]Check: %d problem(s)[/b]" % problems.size()]
		for problem: String in problems:
			lines.append("• " + problem)
		_show(lines)


func _export_map() -> void:
	var root: MapRoot = _map_root()
	if root == null:
		return
	var problems: PackedStringArray = PackedStringArray()
	var path: String = MapExporter.export_map(root, problems)
	_report(path, problems)


func _export_kit() -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if not root is Node3D or root is MapRoot:
		_show(["[color=orange]Open a kit piece scene (assets/kit/<id>/<id>.tscn) first.[/color]"])
		return
	var problems: PackedStringArray = PackedStringArray()
	var path: String = MapExporter.export_kit(root as Node3D, root.scene_file_path, problems)
	_report(path, problems)


func _report(path: String, problems: PackedStringArray) -> void:
	var lines: Array = []
	if path != "":
		lines.append("[color=green]Wrote %s[/color]" % path)
		EditorInterface.get_resource_filesystem().scan()
	else:
		lines.append("[color=red]Nothing written.[/color]")
	for problem: String in problems:
		lines.append("• " + problem)
	_show(lines)


func _show(lines: Array) -> void:
	_output.text = "\n".join(lines)
