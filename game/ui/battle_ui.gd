class_name BattleUi
extends Control
## The root of the battle screen's 2D panels (brief 026b): carries the one
## theme (BattleTheme), applies the interface size (GraphicsSettings), and
## places every panel in its fixed region each frame so nothing overlaps:
##   top left: Undo, Redo, menu;  top centre: turn bar, then online notices,
##   then the centre decisions (upper third);  top right: dice tray, then the
##   scenario panel down the right edge;  left edge: roster;  bottom left:
##   unit card;  bottom centre: action bar, with the weapon row, the
##   confirmation prompt and the message toast stacked above it.

const MARGIN: float = 12.0
const GAP: float = 8.0

var hud: Hud
var tray: DiceTray
var prompt: ConfirmPrompt
var match_hud: MatchHud = null
var net_panel: NetPanel = null
var overrides: OverridePanel = null


func _init() -> void:
	name = "BattleUi"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = BattleTheme.make()


func _process(_delta: float) -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var view: Vector2 = viewport.get_visible_rect().size
	var factor: float = GraphicsSettings.interface_scale(viewport)
	scale = Vector2(factor, factor)
	position = Vector2.ZERO
	size = view / factor
	layout()


## Places every panel (see the class comment).
func layout() -> void:
	if hud == null:
		return
	var w: float = size.x
	var h: float = size.y
	var top_left: Rect2 = _place(hud.top_left, Vector2(MARGIN, MARGIN))
	_place(hud.menu, Vector2(MARGIN, top_left.end.y + 4.0))

	var tray_rect: Rect2 = Rect2(w - MARGIN, MARGIN, 0.0, 0.0)
	if tray.visible:
		tray.size = Vector2.ZERO
		tray_rect = _place(tray, Vector2(w - MARGIN - tray.size.x, MARGIN))

	hud.turn_bar.size = Vector2.ZERO
	var bar_width: float = hud.turn_bar.size.x
	var bar_x: float = clampf((w - bar_width) / 2.0, top_left.end.x + MARGIN, maxf(top_left.end.x + MARGIN, tray_rect.position.x - MARGIN - bar_width))
	var turn: Rect2 = _place(hud.turn_bar, Vector2(bar_x, MARGIN))

	# The centre column under the turn bar: online notices, then the decisions.
	var y: float = turn.end.y + GAP
	var centre: Array[Control] = [net_panel, hud.turn_prompt, hud.key_help]
	if match_hud != null:
		centre.append_array([match_hud.prompt_panel, match_hud.scenario_view, match_hud.groups_view])
	for panel: Control in centre:
		if panel != null and panel.visible:
			panel.size = Vector2.ZERO
			y = _place(panel, Vector2((w - panel.size.x) / 2.0, y)).end.y + GAP
	if hud.banner.visible:
		_place(hud.banner, Vector2((w - hud.banner.size.x) / 2.0, maxf(y, h * 0.28)))

	# Bottom left: the unit card; the action bar between it and the right edge.
	var card_width: float = hud.card.custom_minimum_size.x
	hud.fit_card(maxf(h * 0.45 - 180.0, 60.0))
	hud.card.size = Vector2.ZERO
	var card: Rect2 = Rect2(MARGIN, h - MARGIN, card_width, 0.0)
	if hud.card.visible:
		card = _place(hud.card, Vector2(MARGIN, h - MARGIN - hud.card.size.y))
	var region_left: float = MARGIN + card_width + MARGIN
	var region_width: float = w - MARGIN - region_left
	hud.fit_action_bar(region_width)
	hud.action_bar.size = Vector2.ZERO
	var bar_size: Vector2 = hud.action_bar.size
	var centre_x: float = region_left + region_width / 2.0
	var action: Rect2 = _place(hud.action_bar, Vector2(maxf(region_left, centre_x - bar_size.x / 2.0), h - MARGIN - bar_size.y))
	var stack: float = action.position.y - GAP
	var bottom_rects: Array[Rect2] = [action]
	for panel: Control in [hud.weapon_bar, prompt, hud.toast] as Array[Control]:
		if panel.visible:
			panel.size = Vector2.ZERO
			var at: Vector2 = Vector2(clampf(centre_x - panel.size.x / 2.0, region_left, maxf(region_left, w - MARGIN - panel.size.x)), stack - panel.size.y)
			var placed: Rect2 = _place(panel, at)
			bottom_rects.append(placed)
			stack = placed.position.y - GAP

	# Left edge: the roster, between the top buttons and the unit card.
	var roster_top: float = top_left.end.y + GAP
	var roster_bottom: float = (card.position.y if hud.card.visible else h - MARGIN) - GAP
	hud.roster.set_max_height(roster_bottom - roster_top)
	hud.roster.size = Vector2.ZERO
	var roster: Rect2 = _place(hud.roster, Vector2(MARGIN, roster_top)) if hud.roster.visible else Rect2(MARGIN, roster_top, 0.0, 0.0)
	if overrides != null and overrides.visible:
		overrides.size = Vector2.ZERO
		_place(overrides, Vector2(roster.end.x + MARGIN, roster_top))

	# Right edge: the scenario panel under the tray, above the action bar.
	if match_hud != null and match_hud.panel.visible:
		var panel_x: float = w - MARGIN - match_hud.panel.custom_minimum_size.x
		var top: float = tray_rect.end.y + GAP if tray.visible else turn.end.y + GAP
		var bottom: float = h - MARGIN
		for rect: Rect2 in bottom_rects:
			if rect.end.x > panel_x:
				bottom = minf(bottom, rect.position.y - GAP)
		match_hud.set_max_height(bottom - top)
		match_hud.panel.size = Vector2.ZERO
		_place(match_hud.panel, Vector2(w - MARGIN - match_hud.panel.size.x, top))


## Puts `control` at `at` (its own size) and returns its rectangle.
static func _place(control: Control, at: Vector2) -> Rect2:
	control.position = at.floor()
	return Rect2(control.position, control.size)
