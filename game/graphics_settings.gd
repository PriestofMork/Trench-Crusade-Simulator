class_name GraphicsSettings
extends RefCounted
## The one graphics choice (brief 018): anti-aliasing. Project setting
## "trench_crusade/graphics/anti_aliasing" (Project Settings, Advanced):
## "FXAA" (default; about 10 ms faster than 4x MSAA on Relic Hunt with an
## integrated GPU), "MSAA 2x", "MSAA 4x" or "Off".

const SETTING: String = "trench_crusade/graphics/anti_aliasing"
const CHOICES: PackedStringArray = ["FXAA", "MSAA 2x", "MSAA 4x", "Off"]


## Applies the chosen anti-aliasing to `viewport`.
static func apply(viewport: Viewport) -> void:
	var choice: String = String(ProjectSettings.get_setting(SETTING, "FXAA"))
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	match choice:
		"MSAA 2x":
			viewport.msaa_3d = Viewport.MSAA_2X
		"MSAA 4x":
			viewport.msaa_3d = Viewport.MSAA_4X
		"Off":
			pass
		_:
			viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


## Brief 026b: the battle screen's "Interface size" (Options), saved in
## SETTINGS_FILE. 0 is Auto: 100%, larger on a high-DPI screen where the
## window's own scaling leaves text small, as far as the panels still fit.
const SETTINGS_FILE: String = "user://settings.cfg"
const INTERFACE_SIZES: PackedFloat32Array = [0.0, 0.9, 1.0, 1.1, 1.25, 1.5]
## The smallest panel space (in the screen's 1600x900 units) Auto keeps.
const ROOM: Vector2 = Vector2(1440, 810)

static var _interface_choice: float = -1.0


## The chosen interface size (0: Auto).
static func interface_choice() -> float:
	if _interface_choice < 0.0:
		var config: ConfigFile = ConfigFile.new()
		_interface_choice = 0.0
		if config.load(SETTINGS_FILE) == OK:
			_interface_choice = float(config.get_value("graphics", "interface_size", 0.0))
	return _interface_choice


static func set_interface_choice(value: float) -> void:
	_interface_choice = value
	var config: ConfigFile = ConfigFile.new()
	config.load(SETTINGS_FILE)
	config.set_value("graphics", "interface_size", value)
	config.save(SETTINGS_FILE)


## The factor the battle screen's panels are drawn at in `viewport`.
static func interface_scale(viewport: Viewport) -> float:
	var choice: float = interface_choice()
	if choice > 0.0:
		return choice
	return auto_interface_scale(viewport.get_visible_rect().size, Vector2(DisplayServer.window_get_size()), DisplayServer.screen_get_dpi())


## Auto (plain so it can be tested): the window stretches the screen's
## `visible` units to `window` pixels; on a screen of more than 120 dpi the
## panels grow until a unit is about a point (1/96 inch), within ROOM.
static func auto_interface_scale(visible: Vector2, window: Vector2, dpi: int) -> float:
	if dpi <= 120 or visible.y <= 0.0 or window.y <= 0.0:
		return 1.0
	var points_per_unit: float = (window.y / visible.y) / (dpi / 96.0)
	var wanted: float = clampf(1.0 / points_per_unit, 1.0, 1.5)
	var room: float = minf(visible.x / ROOM.x, visible.y / ROOM.y)
	return clampf(minf(wanted, room), 1.0, 1.5)
