class_name ScatterMode
extends InteractionMode
## A SCATTER blast missed (core waits for a SCATTER decision; brief 014,
## ruling 8): the opponent sees the circle of how far the point may move
## around where it was, and the blast circle following the mouse (kept inside
## that circle, landing on the highest floor there) with rings on the models
## it would hit. A click puts the point there (ScatterCommand). main.gd opens
## this mode while the decision is pending and leaves it once answered.

## Moves of the mouse smaller than this keep the preview.
const POINT_STEP: float = 0.05

## Where the point would land, and what it would hit there.
var _at: Variant = null
var _hits: Array[int] = []


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.SCATTER


## Where the point would land now, or null.
func landing() -> Variant:
	return _at


func shows_sight() -> bool:
	return false


func refresh() -> void:
	var decision: PendingDecision = session.state.pending
	session.blast_view.show_scatter(decision.scatter_from, decision.budget)
	session.message("%s: the blast scatters. Click where its point lands, up to %d\" from where it was." % [
		UiStyle.player_bb(decision.player), int(decision.budget)
	])


func exit() -> void:
	_at = null
	_hits = []
	session.blast_view.clear()
	session.distance_label.visible = false


func click(_screen_position: Vector2) -> bool:
	if _at == null or not is_pending(session.state):
		session.message("Click a spot inside the scatter circle.")
		return true
	session.send(ScatterCommand.new(session.state.pending.player, _target(_at)))
	return true


func hover() -> bool:
	if not is_pending(session.state):
		return true
	var selection: Selection = session.selection
	var point: Variant = selection.hover_override
	if point == null:
		var mouse: Vector2 = selection.mouse()
		point = null if selection.over_ui(mouse) else selection.floor_point(mouse)
	if point == null:
		return true
	var state: GameState = session.state
	var landed: Vector3 = Blast.landing(state, _target(point))
	if _at != null and (_at as Vector3).distance_to(landed) <= POINT_STEP:
		return true
	_at = landed
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var radius: float = Keywords.blast_radius(attacker.weapon_in(state.rules.items, attack.slot), attacker)
	_hits = Blast.hits(state, landed, radius, attacker.player)
	session.blast_view.show_blast(state, landed, radius, _hits, attacker.player)
	var label: Label = session.distance_label
	label.text = "Lands here: hits %s" % (", ".join(_hits.map(func(id: int) -> String: return "model %d" % id)) if not _hits.is_empty() else "nobody")
	label.position = session.camera.unproject_position(landed) + Vector2(18, -34)
	label.visible = true
	return true


## `point` kept within the allowed distance of where the point was.
func _target(point: Vector3) -> Vector3:
	var decision: PendingDecision = session.state.pending
	var from: Vector3 = decision.scatter_from
	var offset: Vector2 = Vector2(point.x - from.x, point.z - from.z)
	if offset.length() > decision.budget:
		offset = offset.normalized() * decision.budget
	return Vector3(from.x + offset.x, point.y, from.z + offset.y)
