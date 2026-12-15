class_name KeyHelp
extends PanelContainer
## Every key and mouse control of the battle screen (brief 026b, ruling 9),
## read from the one list below, so the overlay (H, or the menu) stays right.
## Change CONTROLS when a key changes in main.gd or a mode.

const CONTROLS: Array[Array] = [
	["Left click", "Select a model; move it; pick a target"],
	["Right drag", "Orbit the camera"],
	["Middle drag, WASD, arrows", "Pan the camera"],
	["Wheel", "Zoom"],
	["F2 or Home", "Centre the camera on the selected model"],
	["Tab / Shift+Tab", "Next / previous model that may activate"],
	["Space", "End activation"],
	["G", "Charge"],
	["J", "Charge: climbs and jumps on or off"],
	["R", "Retreat"],
	["T", "Shoot"],
	["1 to 9", "Shoot: pick a ranged weapon"],
	["B", "Shoot: target the ground (BLAST)"],
	["F", "Fight"],
	["I", "Aim"],
	["N", "Line move: next step"],
	["C", "Descent: Drop or Climb down"],
	["Enter", "Confirm"],
	["Esc", "Cancel; leave the mode; deselect; then the menu"],
	["Ctrl+Z / Ctrl+Y", "Undo / redo"],
	["V", "Sight overview"],
	["L", "Rules cylinders"],
	["O", "Overrides"],
	["H", "This list"],
	["Click or any key while dice roll", "Skip to the result"],
]


func _init() -> void:
	name = "KeyHelp"
	theme_type_variation = "DecisionPanel"
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title: RichTextLabel = BattleTheme.rich(18)
	title.text = "[b]Keys and mouse[/b]   [color=#%s](H or Esc closes)[/color]" % UiStyle.DIM_COLOUR.to_html(false)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(title)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	for entry: Array in CONTROLS:
		grid.add_child(BattleTheme.label(String(entry[0]), 15, UiStyle.GOLD_COLOUR))
		grid.add_child(BattleTheme.label(String(entry[1]), 15))
	visible = false
