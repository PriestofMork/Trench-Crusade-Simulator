@tool
extends VBoxContainer
## The "TC Map" dock (brief 016, ruling 4): snapping switches, hex snap and
## its size, the rules view, the scenario overlay, Check, Export map and
## Export kit piece, and the ground brushes (brief 021; lines, ramps and
## duckboard runs: brief 021c). Acts on the scene open in the editor.

## The Make ramp button was pressed.
signal make_ramp

var _output: RichTextLabel
var _scenario: OptionButton
var _scenario_ids: PackedStringArray = PackedStringArray()
## The brush settings' rows, each with the brushes it is shown for.
var _brush_rows: Array[Control] = []
var _brush_uses: Array[Array] = []
var _brush_hint: Label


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
	_add_brushes()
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


func _add_brushes() -> void:
	add_child(_heading("Ground brush (map root selected)"))
	var picker: OptionButton = OptionButton.new()
	for text: String in GroundSheet.BRUSH_NAMES:
		picker.add_item(text)
	picker.selected = TcMapSettings.painting[&"brush"]
	picker.item_selected.connect(func(index: int) -> void:
		TcMapSettings.painting[&"brush"] = index
		_show_brush_rows()
	)
	add_child(picker)
	var land: Array = [GroundSheet.Brush.RAISE, GroundSheet.Brush.LOWER, GroundSheet.Brush.SMOOTH, GroundSheet.Brush.FLATTEN, GroundSheet.Brush.SET]
	var dig: Array = [GroundSheet.Brush.TRENCH]
	var heap: Array = [GroundSheet.Brush.MOUND]
	var lines: Array = []
	lines.assign(GroundSheet.LINE_BRUSHES)
	var modes: OptionButton = OptionButton.new()
	modes.add_item("Freehand")
	modes.add_item("Line")
	modes.selected = 1 if TcMapSettings.painting[&"line"] else 0
	modes.item_selected.connect(func(index: int) -> void:
		TcMapSettings.painting[&"line"] = index == 1
		_show_brush_rows()
	)
	add_child(modes)
	_brush_rows.append(modes)
	_brush_uses.append(lines)
	_slider("Corners", &"corner_radius", 0.0, 6.0, 0.25, lines)
	_slider("Radius", &"radius", 0.25, 12.0, 0.25, land + [GroundSheet.Brush.ERASE, GroundSheet.Brush.NO_DUCKBOARD, GroundSheet.Brush.DUCKBOARD])
	_slider("Strength", &"strength", 0.05, 1.0, 0.05, land)
	_slider("Soft edge", &"soft", 0.0, 1.0, 0.05, land)
	_slider("Height", &"set_height", -6.0, 10.0, 0.25, [GroundSheet.Brush.SET])
	_slider("Width", &"trench_width", 1.0, 6.0, 0.1, dig + [GroundSheet.Brush.RAMP])
	_slider("Depth", &"trench_depth", 0.5, 4.0, 0.1, dig)
	var styles: OptionButton = OptionButton.new()
	for k: int in range(1, Ground.STYLE_NAMES.size()):
		styles.add_item("Wall: %s" % Ground.STYLE_NAMES[k])
	styles.selected = int(TcMapSettings.painting[&"style"]) - 1
	styles.item_selected.connect(func(index: int) -> void: TcMapSettings.painting[&"style"] = index + 1)
	add_child(styles)
	_brush_rows.append(styles)
	_brush_uses.append(dig)
	_slider("Width", &"mound_width", 1.0, 24.0, 0.25, heap)
	_slider("Height", &"mound_height", 0.25, 8.0, 0.25, heap)
	_slider("Steepness", &"mound_steepness", 5.0, 60.0, 1.0, heap)
	var make: Button = Button.new()
	make.text = "Make ramp"
	make.pressed.connect(func() -> void: make_ramp.emit())
	add_child(make)
	_brush_rows.append(make)
	_brush_uses.append([GroundSheet.Brush.RAMP])
	_brush_hint = Label.new()
	_brush_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_brush_hint)
	_show_brush_rows()


func _slider(text: String, setting: StringName, low: float, high: float, step: float, uses: Array) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	var label: Label = Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(76, 0)
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = TcMapSettings.painting[setting]
	row.add_child(slider)
	var number: Label = Label.new()
	number.text = str(snappedf(slider.value, 0.01))
	number.custom_minimum_size = Vector2(36, 0)
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		TcMapSettings.painting[setting] = value
		number.text = str(snappedf(value, 0.01))
	)
	_brush_rows.append(row)
	_brush_uses.append(uses)


## Only the settings of the picked brush are shown.
func _show_brush_rows() -> void:
	var brush: int = TcMapSettings.painting[&"brush"]
	for k: int in _brush_rows.size():
		_brush_rows[k].visible = _brush_uses[k].has(brush)
	var line: bool = TcMapSettings.painting[&"line"] and GroundSheet.LINE_BRUSHES.has(brush)
	match brush:
		_ when line:
			_brush_hint.text = "Click to add corners; Enter, a double click or clicking the last corner again finishes. Backspace takes back a corner, Escape cancels. Snaps to 15° steps and onto trenches' middle lines; Shift: 90° steps; Alt: no snapping."
		GroundSheet.Brush.RAISE, GroundSheet.Brush.LOWER:
			_brush_hint.text = "Shift swaps raise and lower."
		GroundSheet.Brush.FLATTEN:
			_brush_hint.text = "Flattens to the height where the stroke begins."
		GroundSheet.Brush.RAMP:
			_brush_hint.text = "Click the foot, then the top. Drag either end to move it; Enter or Make ramp makes it, Escape cancels. Ends snap to the trench floor and the ground above, turns to 15° steps; Shift: 90° steps; Alt: no snapping."
		GroundSheet.Brush.DUCKBOARD_RUN:
			_brush_hint.text = "Drag to lay planks along the way (drawing only)."
		GroundSheet.Brush.NO_DUCKBOARD:
			_brush_hint.text = "Also takes away the hand-placed runs it touches."
		_:
			_brush_hint.text = ""
	_brush_hint.visible = _brush_hint.text != ""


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
